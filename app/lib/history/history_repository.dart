import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../models/telemetry.dart';
import 'bucket.dart';
import 'history_store.dart';

/// Charts and activity periods break when readings are further apart than this.
const Duration kSampleGap = Duration(seconds: 15);

const Duration kRawRetention = Duration(hours: 6);
const Duration kMinuteRetention = Duration(days: 7);
const Duration kHourRetention = Duration(days: 90);
const List<int> kRetentionChoices = [30, 90, 365, 730];
const int kDefaultRetentionDays = 365;

const int _maxRaw = 21600;
const int _maxSegments = 20000;
const Duration _batteryBreak = Duration(minutes: 10);
const Duration _pruneEvery = Duration(hours: 1);

/// A continuous period with the same reported activity.
class ActivitySegment {
  const ActivitySegment(this.activity, this.start, this.end);

  final String activity;
  final DateTime start;
  final DateTime end;

  Duration get duration => end.difference(start);

  Map<String, Object?> toJson() => {
    'a': activity,
    's': start.millisecondsSinceEpoch,
    'e': end.millisecondsSinceEpoch,
  };

  static ActivitySegment? fromJson(Object? json) {
    if (json is! Map) return null;
    final activity = json['a'];
    final start = json['s'];
    final end = json['e'];
    if (activity is! String || start is! int || end is! int) return null;
    return ActivitySegment(
      activity,
      DateTime.fromMillisecondsSinceEpoch(start),
      DateTime.fromMillisecondsSinceEpoch(end),
    );
  }
}

class LastReading {
  const LastReading(this.time, this.value);

  final DateTime time;
  final num value;
}

/// Recorded readings at four levels of detail, bounded by age.
///
/// Everything is held in memory for quick range queries; only changed records
/// are written to the [store] when [flush] is called. Without a store nothing
/// survives the app, which is how simulated data is kept apart.
class HistoryRepository {
  HistoryRepository({
    this.store,
    int retentionDays = kDefaultRetentionDays,
    DateTime Function()? clock,
  }) : _retentionDays = retentionDays,
       _clock = clock ?? DateTime.now;

  final HistoryStore? store;
  final DateTime Function() _clock;
  int _retentionDays;

  /// True when history cannot be saved on this device.
  bool storageFailed = false;

  final SplayTreeMap<int, Telemetry> _raw = SplayTreeMap<int, Telemetry>();
  final Map<Resolution, SplayTreeMap<int, Bucket>> _buckets = {
    for (final level in Resolution.values) level: SplayTreeMap<int, Bucket>(),
  };
  final SplayTreeMap<int, ActivitySegment> _segments =
      SplayTreeMap<int, ActivitySegment>();
  final Map<Metric, LastReading> _latest = {};

  DateTime? _lastRecordedAt;
  bool _segmentOpen = false;
  double? _batteryReference;
  DateTime? _batteryAt;
  DateTime? _lastPrune;

  /// Records changed since the last flush, as (collection, key).
  final Set<(String, int)> _dirty = {};
  Future<void> _queue = Future<void>.value();

  int get retentionDays => _retentionDays;

  set retentionDays(int days) {
    if (days == _retentionDays) return;
    _retentionDays = days;
    _prune();
    flush();
  }

  DateTime? get lastRecordedAt => _lastRecordedAt;

  LastReading? latest(Metric metric) => _latest[metric];

  ActivitySegment? get latestSegment {
    final key = _segments.lastKey();
    return key == null ? null : _segments[key];
  }

  /// All full-resolution readings still kept, oldest first.
  List<Telemetry> get samples => _raw.values.toList();

  List<Telemetry> samplesBetween(DateTime from, DateTime to) =>
      _range(_raw, from, to);

  /// The newest [count] readings taken at or after [since], oldest first.
  List<Telemetry> recent(int count, {required DateTime since}) {
    final result = <Telemetry>[];
    var key = _raw.lastKey();
    while (key != null &&
        key >= since.millisecondsSinceEpoch &&
        result.length < count) {
      result.add(_raw[key]!);
      key = _raw.lastKeyBefore(key);
    }
    return result.reversed.toList();
  }

  /// Aggregates starting at or after [from] and before [to].
  List<Bucket> buckets(Resolution level, DateTime from, DateTime to) =>
      _range(_buckets[level]!, from, to);

  /// Activity periods overlapping the interval, cut to fit it, oldest first.
  List<ActivitySegment> segments(DateTime from, DateTime to) => [
    for (final segment in _segments.values)
      if (segment.start.isBefore(to) && !segment.end.isBefore(from))
        ActivitySegment(
          segment.activity,
          segment.start.isBefore(from) ? from : segment.start,
          segment.end.isAfter(to) ? to : segment.end,
        ),
  ];

  /// The oldest time with any recorded data, or null when empty.
  DateTime? get earliest {
    DateTime? result;
    void consider(DateTime? time) {
      if (time == null) return;
      if (result == null || time.isBefore(result!)) result = time;
    }

    for (final level in _buckets.values) {
      final key = level.firstKey();
      if (key != null) consider(level[key]!.start);
    }
    final segment = _segments.firstKey();
    if (segment != null) consider(_segments[segment]!.start);
    return result;
  }

  /// Whether data at [level] is still complete back to [from].
  bool keeps(Resolution level, DateTime from) =>
      !from.isBefore(_clock().subtract(_retention(level)));

  Future<void> load() async {
    final target = store;
    if (target == null) return;
    try {
      final data = await target.load();
      for (final entry in (data['raw'] ?? const {}).entries) {
        final sample = Telemetry.fromJson(entry.value);
        if (sample != null) _raw[entry.key] = sample;
      }
      for (final level in Resolution.values) {
        for (final entry in (data[level.name] ?? const {}).entries) {
          final bucket = Bucket.fromJson(entry.value);
          if (bucket != null) _buckets[level]![entry.key] = bucket;
        }
      }
      for (final entry in (data['activity'] ?? const {}).entries) {
        final segment = ActivitySegment.fromJson(entry.value);
        if (segment != null) _segments[entry.key] = segment;
      }
      _loadMeta(data['meta']?[0]);
    } catch (error) {
      debugPrint('History could not be loaded: $error');
      storageFailed = true;
    }
    _prune();
  }

  /// Adds one reading. A second reading with the same timestamp is ignored.
  void record(Telemetry sample) {
    final time = sample.timestamp;
    final key = time.millisecondsSinceEpoch;
    if (_raw.containsKey(key)) return;
    _raw[key] = sample;
    _dirty.add(('raw', key));

    final used = _batteryDrop(sample);
    for (final level in Resolution.values) {
      final start = level.floor(time);
      final startKey = start.millisecondsSinceEpoch;
      final bucket = _buckets[level]![startKey] ??= Bucket(start);
      bucket.addSample(sample);
      bucket.batteryUsed += used;
      _dirty.add((level.name, startKey));
    }

    _recordActivity(sample);
    for (final metric in Metric.values) {
      final value = metric.of(sample);
      if (value != null) _latest[metric] = LastReading(time, value);
    }
    _lastRecordedAt = time;
    _dirty.add(('meta', 0));
    _trimRaw();

    final last = _lastPrune;
    if (last == null || _clock().difference(last) >= _pruneEvery) _prune();
  }

  /// Saves what changed since the previous call.
  Future<void> flush() {
    final target = store;
    if (target == null) {
      _dirty.clear();
      return _queue;
    }
    if (_dirty.isEmpty) return _queue;
    final keys = _dirty.toList();
    final writes = [
      for (final (collection, key) in keys)
        HistoryWrite(collection, key, _encode(collection, key)),
    ];
    _dirty.clear();
    return _queue = _queue.then((_) async {
      try {
        await target.commit(writes);
        storageFailed = false;
      } catch (error) {
        debugPrint('History could not be saved: $error');
        storageFailed = true;
        _dirty.addAll(keys);
      }
    });
  }

  Future<void> clear() {
    _raw.clear();
    for (final level in _buckets.values) {
      level.clear();
    }
    _segments.clear();
    _latest.clear();
    _dirty.clear();
    _lastRecordedAt = null;
    _segmentOpen = false;
    _batteryReference = null;
    _batteryAt = null;
    final target = store;
    if (target == null) return _queue;
    return _queue = _queue.then((_) async {
      try {
        await target.clear();
      } catch (error) {
        debugPrint('History could not be cleared: $error');
        storageFailed = true;
      }
    });
  }

  static List<T> _range<T>(
    SplayTreeMap<int, T> map,
    DateTime from,
    DateTime to,
  ) {
    final result = <T>[];
    final end = to.millisecondsSinceEpoch;
    var key = map.firstKeyAfter(from.millisecondsSinceEpoch - 1);
    while (key != null && key < end) {
      result.add(map[key] as T);
      key = map.firstKeyAfter(key);
    }
    return result;
  }

  Duration _retention(Resolution level) {
    final chosen = Duration(days: _retentionDays);
    final limit = switch (level) {
      Resolution.minute => kMinuteRetention,
      Resolution.hour => kHourRetention,
      Resolution.day => chosen,
    };
    return limit < chosen ? limit : chosen;
  }

  /// Observed percentage drop since the previous reading. A rise of more than
  /// two points (charging) or a long gap starts again without counting, and a
  /// reading that flickers by one point is not counted twice.
  double _batteryDrop(Telemetry sample) {
    final level = sample.battery?.toDouble();
    if (level == null) return 0;
    final reference = _batteryReference;
    final previousAt = _batteryAt;
    _batteryAt = sample.timestamp;
    if (reference == null ||
        previousAt == null ||
        sample.timestamp.difference(previousAt) > _batteryBreak ||
        level > reference + 2) {
      _batteryReference = level;
      return 0;
    }
    if (level >= reference) return 0;
    _batteryReference = level;
    return reference - level;
  }

  void _recordActivity(Telemetry sample) {
    final activity = sample.activity;
    final time = sample.timestamp;
    final last = latestSegment;
    // The segment this reading directly follows, if any.
    final running =
        _segmentOpen &&
            last != null &&
            !time.isBefore(last.end) &&
            time.difference(last.end) <= kSampleGap
        ? last
        : null;

    if (activity == null) {
      _segmentOpen = false;
      return;
    }
    if (running != null) {
      // The previous activity lasted until this reading.
      _putSegment(ActivitySegment(running.activity, running.start, time));
    }
    if (running == null || running.activity != activity) {
      _putSegment(ActivitySegment(activity, time, time));
    }
    _segmentOpen = true;
  }

  void _putSegment(ActivitySegment segment) {
    final key = segment.start.millisecondsSinceEpoch;
    _segments[key] = segment;
    _dirty.add(('activity', key));
  }

  void _trimRaw() {
    final cutoff = _clock().subtract(kRawRetention).millisecondsSinceEpoch;
    var key = _raw.firstKey();
    while (key != null && (key < cutoff || _raw.length > _maxRaw)) {
      _raw.remove(key);
      _dirty.add(('raw', key));
      key = _raw.firstKey();
    }
  }

  void _prune() {
    final now = _clock();
    _lastPrune = now;
    _trimRaw();
    for (final level in Resolution.values) {
      final map = _buckets[level]!;
      final cutoff = level
          .floor(now.subtract(_retention(level)))
          .millisecondsSinceEpoch;
      var key = map.firstKey();
      while (key != null && key < cutoff) {
        map.remove(key);
        _dirty.add((level.name, key));
        key = map.firstKey();
      }
    }
    final oldest = now.subtract(Duration(days: _retentionDays));
    var key = _segments.firstKey();
    while (key != null &&
        (_segments[key]!.end.isBefore(oldest) ||
            _segments.length > _maxSegments)) {
      _segments.remove(key);
      _dirty.add(('activity', key));
      key = _segments.firstKey();
    }
  }

  Map<String, Object?>? _encode(String collection, int key) {
    switch (collection) {
      case 'raw':
        return _raw[key]?.toJson();
      case 'activity':
        return _segments[key]?.toJson();
      case 'meta':
        return {
          'last': _lastRecordedAt?.millisecondsSinceEpoch,
          'batteryReference': _batteryReference,
          'batteryAt': _batteryAt?.millisecondsSinceEpoch,
          'latest': {
            for (final entry in _latest.entries)
              entry.key.name: [
                entry.value.time.millisecondsSinceEpoch,
                entry.value.value,
              ],
          },
        };
      default:
        return _buckets[Resolution.values.byName(collection)]![key]?.toJson();
    }
  }

  void _loadMeta(Map<String, Object?>? meta) {
    if (meta == null) return;
    DateTime? time(Object? value) =>
        value is int ? DateTime.fromMillisecondsSinceEpoch(value) : null;
    _lastRecordedAt = time(meta['last']);
    final reference = meta['batteryReference'];
    if (reference is num) _batteryReference = reference.toDouble();
    _batteryAt = time(meta['batteryAt']);
    final latest = meta['latest'];
    if (latest is! Map) return;
    for (final metric in Metric.values) {
      final entry = latest[metric.name];
      if (entry is! List || entry.length != 2) continue;
      final at = time(entry[0]);
      final value = entry[1];
      if (at != null && value is num) _latest[metric] = LastReading(at, value);
    }
  }
}
