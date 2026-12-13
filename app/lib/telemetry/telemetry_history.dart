import 'dart:collection';

import '../models/telemetry.dart';

/// Breaks charts and activity periods when samples are further apart than this.
const Duration kSampleGap = Duration(seconds: 15);

/// Bounded list of recent samples, oldest first.
class TelemetryHistory {
  TelemetryHistory({this.capacity = 1800});

  final int capacity;
  final List<Telemetry> _samples = [];

  List<Telemetry> get samples => UnmodifiableListView(_samples);
  bool get isEmpty => _samples.isEmpty;

  void add(Telemetry sample) {
    _samples.add(sample);
    _trim();
  }

  void addAll(Iterable<Telemetry> samples) {
    _samples.addAll(samples);
    _trim();
  }

  void clear() => _samples.clear();

  /// The newest [count] samples, optionally limited to a time [within] the
  /// newest one so that an old session does not appear as recent movement.
  List<Telemetry> recent(int count, {Duration? within}) {
    if (_samples.isEmpty) return const [];
    var start = _samples.length > count ? _samples.length - count : 0;
    if (within != null) {
      final cutoff = _samples.last.timestamp.subtract(within);
      while (_samples[start].timestamp.isBefore(cutoff)) {
        start++;
      }
    }
    return _samples.sublist(start);
  }

  void _trim() {
    if (_samples.length > capacity) {
      _samples.removeRange(0, _samples.length - capacity);
    }
  }
}

/// Summary of the readings that are actually present.
class SeriesStats {
  const SeriesStats(this.min, this.max, this.average, this.count);

  final num min;
  final num max;
  final double average;
  final int count;

  static SeriesStats? of(Iterable<num?> values) {
    num? min;
    num? max;
    var sum = 0.0;
    var count = 0;
    for (final value in values) {
      if (value == null) continue;
      if (min == null || value < min) min = value;
      if (max == null || value > max) max = value;
      sum += value;
      count++;
    }
    if (min == null || max == null) return null;
    return SeriesStats(min, max, sum / count, count);
  }
}

/// A continuous period with the same reported activity.
class ActivitySegment {
  const ActivitySegment(this.activity, this.start, this.end);

  final String activity;
  final DateTime start;
  final DateTime end;

  Duration get duration => end.difference(start);
}

/// Groups samples into activity periods, oldest first. Samples without an
/// activity and gaps in the data both end a period.
List<ActivitySegment> activitySegments(List<Telemetry> samples) {
  final segments = <ActivitySegment>[];
  String? activity;
  DateTime? start;
  DateTime? end;

  void close() {
    if (activity != null) {
      segments.add(ActivitySegment(activity!, start!, end!));
    }
    activity = null;
  }

  for (final sample in samples) {
    final next = sample.activity;
    final previous = end;
    final gap =
        previous != null && sample.timestamp.difference(previous) > kSampleGap;
    if (next != activity || gap) {
      close();
      activity = next;
      start = sample.timestamp;
    }
    end = sample.timestamp;
  }
  close();
  return segments;
}
