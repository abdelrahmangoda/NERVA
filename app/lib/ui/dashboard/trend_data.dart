/// The points of the dashboard's Vital Trends chart, from recorded readings
/// only. A null entry breaks the line where nothing was recorded.
library;

import 'dart:math' as math;

import '../../history/bucket.dart';
import '../../history/history_period.dart';
import '../../history/history_repository.dart';

const Duration _shortestLive = Duration(minutes: 5);
const Duration _longestLive = Duration(minutes: 90);

class TrendPoint {
  const TrendPoint(this.time, this.value);

  final DateTime time;
  final double value;
}

class TrendData {
  const TrendData(this.period, this.points);

  final Period period;
  final List<TrendPoint?> points;

  Iterable<TrendPoint> get recorded => points.nonNulls;
}

TrendData trendData(
  HistoryRepository history,
  HistoryRange range,
  Metric metric,
  DateTime now,
) {
  if (range == HistoryRange.live) return _live(history, metric, now);

  final period = Period.containing(range, now);
  final points = <TrendPoint?>[];
  for (final slot in buildSlots(history, period)) {
    final stat = slot.data?[metric];
    if (stat == null) {
      if (points.isNotEmpty && points.last != null) points.add(null);
    } else {
      points.add(TrendPoint(slot.middle, stat.average));
    }
  }
  return TrendData(period, points);
}

/// The live view grows with what has been recorded, from 5 to 90 minutes, and
/// averages neighbouring readings so the line stays readable.
TrendData _live(HistoryRepository history, Metric metric, DateTime now) {
  final end = now.add(const Duration(seconds: 1));
  final samples = [
    for (final sample in history.samplesBetween(
      now.subtract(_longestLive),
      end,
    ))
      if (metric.of(sample) != null) sample,
  ];
  var window = samples.isEmpty
      ? const Duration(minutes: 30)
      : now.difference(samples.first.timestamp);
  if (window < _shortestLive) window = _shortestLive;
  if (window > _longestLive) window = _longestLive;

  final step = math.max(1000, window.inMilliseconds ~/ 60);
  final gap = Duration(
    milliseconds: math.max(3 * step, kSampleGap.inMilliseconds),
  );
  final points = <TrendPoint?>[];
  var sum = 0.0;
  var count = 0;
  int? slot;
  DateTime? last;

  void close() {
    if (count > 0) points.add(TrendPoint(last!, sum / count));
    sum = 0;
    count = 0;
  }

  for (final sample in samples) {
    final time = sample.timestamp;
    final current = time.millisecondsSinceEpoch ~/ step;
    final broken = last != null && time.difference(last!) > gap;
    if (current != slot || broken) close();
    if (broken) points.add(null);
    slot = current;
    last = time;
    sum += metric.of(sample)!;
    count++;
  }
  close();
  return TrendData(Period(HistoryRange.live, now.subtract(window), now), points);
}

/// Bounds and grid lines of the value axis: the design's range, widened when
/// the readings need it.
(double, double, List<double>) trendAxis(Iterable<TrendPoint> points, bool spo2) {
  final step = spo2 ? 5.0 : 20.0;
  var low = spo2 ? 85.0 : 40.0;
  var high = 100.0;
  for (final point in points) {
    low = math.min(low, (point.value / step).floorToDouble() * step);
    if (!spo2) {
      high = math.max(high, (point.value / step).ceilToDouble() * step);
    }
  }
  final spacing = step * math.max(1, ((high - low) / step / 4).ceil());
  return (
    low,
    high,
    [for (var value = low; value <= high + 0.01; value += spacing) value],
  );
}
