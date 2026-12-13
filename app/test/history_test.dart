import 'package:flutter_test/flutter_test.dart';
import 'package:vitasense/telemetry/telemetry_history.dart';
import 'package:vitasense/ui/widgets/line_chart.dart';

import 'support.dart';

void main() {
  final start = DateTime(2026, 1, 1, 12);
  DateTime after(int seconds) => start.add(Duration(seconds: seconds));

  test('history is bounded and keeps the newest samples', () {
    final history = TelemetryHistory(capacity: 3);
    for (var i = 0; i < 5; i++) {
      history.add(sample(at: after(i), heartRate: 60 + i));
    }
    expect(history.samples.map((s) => s.heartRate), [62, 63, 64]);
    expect(history.recent(2).map((s) => s.heartRate), [63, 64]);
  });

  test('recent readings exclude an old session', () {
    final history = TelemetryHistory()
      ..add(sample(at: after(0)))
      ..add(sample(at: after(3600)));
    expect(history.recent(40, within: const Duration(minutes: 5)).length, 1);
  });

  test('statistics ignore missing readings', () {
    final stats = SeriesStats.of([80, null, 70, 90])!;
    expect(stats.min, 70);
    expect(stats.max, 90);
    expect(stats.average, 80);
    expect(stats.count, 3);
    expect(SeriesStats.of([null]), isNull);
  });

  test('activity periods split on change, gap and missing activity', () {
    final segments = activitySegments([
      sample(at: after(0)),
      sample(at: after(1)),
      sample(at: after(2), activity: 'Running'),
      sample(at: after(60), activity: 'Running'),
      sample(at: after(61), activity: null),
      sample(at: after(62)),
    ]);
    expect(segments.map((s) => s.activity), [
      'Walking',
      'Running',
      'Running',
      'Walking',
    ]);
    expect(segments.first.duration, const Duration(seconds: 1));
  });

  test('chart axis limits are round numbers that cover the data', () {
    expect(niceCeil(7), 10);
    expect(niceCeil(24), 25);
    expect(niceCeil(120), 200);
    expect(niceCeil(0), 1);
  });
}
