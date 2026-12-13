import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:vitasense/history/bucket.dart';
import 'package:vitasense/history/history_period.dart';
import 'package:vitasense/history/history_repository.dart';
import 'package:vitasense/history/history_store.dart';
import 'package:vitasense/history/sembast_history_store.dart';
import 'package:vitasense/models/telemetry.dart';
import 'package:vitasense/ui/widgets/line_chart.dart';

import 'support.dart';

void main() {
  // A Wednesday, away from any daylight saving change.
  final now = DateTime(2026, 3, 18, 12);
  DateTime ago(int seconds) => now.subtract(Duration(seconds: seconds));
  final dayStart = DateTime(2026, 3, 18);
  final dayEnd = DateTime(2026, 3, 19);

  HistoryRepository repository({HistoryStore? store}) =>
      HistoryRepository(store: store, clock: () => now);

  test('readings are aggregated by minute, hour and day', () {
    final history = repository()
      ..record(sample(at: DateTime(2026, 3, 18, 11), heartRate: 60))
      ..record(sample(at: DateTime(2026, 3, 18, 11, 0, 30), heartRate: 80))
      ..record(sample(at: DateTime(2026, 3, 18, 11, 20), heartRate: 100));
    expect(history.buckets(Resolution.minute, dayStart, dayEnd).length, 2);
    final hour = history.buckets(Resolution.hour, dayStart, dayEnd).single;
    final stat = hour[Metric.heartRate]!;
    expect(stat.count, 3);
    expect(stat.min, 60);
    expect(stat.max, 100);
    expect(stat.average, 80);
    expect(history.buckets(Resolution.day, dayStart, dayEnd).length, 1);
  });

  test('missing readings and repeated samples are not counted', () {
    final reading = sample(at: ago(10), heartRate: null);
    final history = repository()
      ..record(reading)
      ..record(reading);
    final day = history.buckets(Resolution.day, dayStart, dayEnd).single;
    expect(day[Metric.heartRate], isNull);
    expect(day[Metric.spo2]!.count, 1);
    expect(history.samples.length, 1);
  });

  test('opposite rotations do not cancel out', () {
    final history = repository()
      ..record(sample(at: ago(2), gyro: const Axes(30, 0, 0)))
      ..record(sample(at: ago(1), gyro: const Axes(-30, 0, 0)));
    final day = history.buckets(Resolution.day, dayStart, dayEnd).single;
    final stat = day[Metric.gyroX]!;
    expect(stat.average, 0);
    expect(stat.meanAbs, 30);
    expect(stat.peakAbs, 30);
    expect(stat.min, -30);
    expect(stat.max, 30);
  });

  test('history survives a restart and unchanged data is not rewritten', () async {
    final store = MemoryHistoryStore();
    final first = repository(store: store)..record(sample(at: ago(5)));
    await first.flush();
    await first.flush();
    expect(store.commits, 1);

    final second = repository(store: store);
    await second.load();
    expect(second.samples.single.heartRate, 78);
    expect(second.buckets(Resolution.hour, dayStart, dayEnd), isNotEmpty);
    expect(second.segments(dayStart, dayEnd).single.activity, 'Walking');
    expect(second.latest(Metric.battery)!.value, 82);
    expect(second.lastRecordedAt, ago(5));
  });

  test('the database store saves, reloads and clears', () async {
    final database = await newDatabaseFactoryMemory().openDatabase('test.db');
    final store = SembastHistoryStore(database);
    final first = repository(store: store)..record(sample(at: ago(5)));
    await first.flush();

    final second = repository(store: store);
    await second.load();
    expect(second.samples.single.motion.gyro!.y, -2.5);
    expect(second.buckets(Resolution.minute, dayStart, dayEnd), isNotEmpty);

    await second.clear();
    final third = repository(store: store);
    await third.load();
    expect(third.samples, isEmpty);
    expect(third.earliest, isNull);
    await database.close();
  });

  test('old detail is dropped while summaries remain', () {
    final old = DateTime(2026, 2, 6, 12);
    final history = repository()..record(sample(at: old));
    final end = DateTime(2026, 2, 7);
    final start = DateTime(2026, 2, 6);
    expect(history.samples, isEmpty);
    expect(history.buckets(Resolution.minute, start, end), isEmpty);
    expect(history.buckets(Resolution.hour, start, end), isNotEmpty);
    expect(history.buckets(Resolution.day, start, end), isNotEmpty);

    history.retentionDays = 30;
    expect(history.buckets(Resolution.hour, start, end), isEmpty);
    expect(history.buckets(Resolution.day, start, end), isEmpty);
    expect(history.segments(start, end), isEmpty);
  });

  test('activity periods split on change, gap and missing activity', () {
    final history = repository();
    for (final (seconds, activity) in [
      (100, 'Walking'),
      (99, 'Walking'),
      (98, 'Running'),
      (97, 'Running'),
      (40, 'Running'),
      (39, null),
      (38, 'Walking'),
    ]) {
      history.record(sample(at: ago(seconds), activity: activity));
    }
    final segments = history.segments(dayStart, dayEnd);
    expect(segments.map((s) => s.activity), [
      'Walking',
      'Running',
      'Running',
      'Walking',
    ]);
    expect(segments.map((s) => s.duration.inSeconds), [2, 1, 0, 0]);
  });

  test('charge used ignores flicker, charging and long gaps', () {
    final history = repository();
    var seconds = 2000;
    for (final level in [80, 81, 80, 81, 79, 90, 89]) {
      history.record(sample(at: ago(seconds--), battery: level));
    }
    history.record(sample(at: ago(10), battery: 50));
    final day = history.buckets(Resolution.day, dayStart, dayEnd).single;
    expect(day.batteryUsed, 2);
  });

  test('recent readings exclude an old session', () {
    final history = repository()
      ..record(sample(at: ago(3600)))
      ..record(sample(at: ago(1)));
    expect(history.recent(40, since: ago(300)).length, 1);
    expect(history.samples.length, 2);
  });

  test('periods follow the calendar', () {
    final week = Period.containing(HistoryRange.week, now);
    expect(week.start, DateTime(2026, 3, 14));
    expect(week.end, DateTime(2026, 3, 21));
    expect(week.previous.start, DateTime(2026, 3, 7));
    expect(week.next.start, DateTime(2026, 3, 21));

    final month = Period.containing(HistoryRange.month, now);
    expect(month.previous.start, DateTime(2026, 2));
    expect(month.previous.end, DateTime(2026, 3));
    final year = Period.containing(HistoryRange.year, now);
    expect(year.previous.start, DateTime(2025));
  });

  test('chart intervals use the finest data still kept', () {
    final history = repository()
      ..record(sample(at: DateTime(2026, 3, 18, 11, 5)))
      ..record(sample(at: DateTime(2026, 2, 26, 9)));

    final today = buildSlots(
      history,
      Period.containing(HistoryRange.day, now),
    );
    expect(today.length, 144);
    expect(today.where((slot) => slot.data != null).single.start.hour, 11);

    final older = buildSlots(
      history,
      Period.containing(HistoryRange.day, DateTime(2026, 2, 26)),
    );
    expect(older.length, 24);
    expect(older[9].data, isNotNull);

    final year = buildSlots(
      history,
      Period.containing(HistoryRange.year, now),
    );
    expect(year.length, 12);
    expect(totalOf(year)[Metric.heartRate]!.count, 2);
    expect(year.where((slot) => slot.data != null).length, 2);
  });

  test('readings past a limit are grouped into runs', () {
    Slot slot(int minute, int? value) {
      final at = DateTime(2026, 3, 18, 10, minute);
      return Slot(at, at, Bucket.of(sample(at: at, heartRate: value)));
    }

    final slots = [
      slot(0, 80),
      slot(1, 130),
      slot(2, 140),
      slot(3, 80),
      slot(4, 40),
    ];
    // Single readings more than the sample gap apart stay separate.
    final found = excursions(slots, Metric.heartRate, low: 50, high: 120);
    expect(found.map((e) => e.highest), [130, 140, null]);
    expect(found.last.lowest, 40);
    expect(excursions(slots, Metric.heartRate), isEmpty);
  });

  test('chart axis limits are round numbers that cover the data', () {
    expect(niceCeil(7), 10);
    expect(niceCeil(24), 25);
    expect(niceCeil(120), 200);
    expect(niceCeil(0), 1);
  });
}
