/// Calendar periods and the chart intervals inside them.
library;

import 'bucket.dart';
import 'history_repository.dart';

/// Weeks run Saturday to Friday.
const int kWeekStartDay = DateTime.saturday;

enum HistoryRange {
  live('Live'),
  day('Day'),
  week('Week'),
  month('Month'),
  year('Year');

  const HistoryRange(this.label);
  final String label;
}

/// A span of time from [start] up to, not including, [end].
class Period {
  const Period(this.range, this.start, this.end);

  /// The last [window] up to [now].
  factory Period.live(DateTime now, Duration window) => Period(
    HistoryRange.live,
    now.subtract(window),
    now.add(const Duration(seconds: 1)),
  );

  /// The calendar day, week, month or year containing [time].
  factory Period.containing(HistoryRange range, DateTime time) {
    final day = DateTime(time.year, time.month, time.day);
    switch (range) {
      case HistoryRange.live:
      case HistoryRange.day:
        return Period(range, day, DateTime(day.year, day.month, day.day + 1));
      case HistoryRange.week:
        final back = (day.weekday - kWeekStartDay + 7) % 7;
        final first = DateTime(day.year, day.month, day.day - back);
        return Period(
          range,
          first,
          DateTime(first.year, first.month, first.day + 7),
        );
      case HistoryRange.month:
        return Period(
          range,
          DateTime(day.year, day.month),
          DateTime(day.year, day.month + 1),
        );
      case HistoryRange.year:
        return Period(range, DateTime(day.year), DateTime(day.year + 1));
    }
  }

  final HistoryRange range;
  final DateTime start;
  final DateTime end;

  Period get previous => Period.containing(
    range,
    DateTime(start.year, start.month, start.day - 1),
  );

  Period get next => Period.containing(range, end);

  bool contains(DateTime time) => !time.isBefore(start) && time.isBefore(end);
}

/// One chart interval. [data] is null when nothing was recorded in it.
class Slot {
  const Slot(this.start, this.end, this.data);

  final DateTime start;
  final DateTime end;
  final Bucket? data;

  DateTime get middle =>
      start.add(Duration(microseconds: end.difference(start).inMicroseconds ~/ 2));
}

/// The chart intervals of a period, using the finest data still kept. Live
/// periods have one slot per reading.
List<Slot> buildSlots(HistoryRepository history, Period period) {
  if (period.range == HistoryRange.live) {
    return [
      for (final sample in history.samplesBetween(period.start, period.end))
        Slot(sample.timestamp, sample.timestamp, Bucket.of(sample)),
    ];
  }

  Resolution level;
  DateTime Function(DateTime) advance;
  DateTime addDay(DateTime t) => DateTime(t.year, t.month, t.day + 1);
  DateTime addHour(DateTime t) => t.add(const Duration(hours: 1));

  switch (period.range) {
    case HistoryRange.live:
    case HistoryRange.day:
      if (history.keeps(Resolution.minute, period.start)) {
        level = Resolution.minute;
        advance = (t) => t.add(const Duration(minutes: 10));
      } else if (history.keeps(Resolution.hour, period.start)) {
        level = Resolution.hour;
        advance = addHour;
      } else {
        level = Resolution.day;
        advance = addDay;
      }
    case HistoryRange.week:
      if (history.keeps(Resolution.hour, period.start)) {
        level = Resolution.hour;
        advance = addHour;
      } else {
        level = Resolution.day;
        advance = addDay;
      }
    case HistoryRange.month:
      level = Resolution.day;
      advance = addDay;
    case HistoryRange.year:
      level = Resolution.day;
      advance = (t) => DateTime(t.year, t.month + 1);
  }

  final slots = <Slot>[];
  var start = period.start;
  while (start.isBefore(period.end)) {
    var end = advance(start);
    if (end.isAfter(period.end)) end = period.end;
    final parts = history.buckets(level, start, end);
    Bucket? data;
    if (parts.isNotEmpty) {
      data = Bucket(start);
      for (final part in parts) {
        data.merge(part);
      }
    }
    slots.add(Slot(start, end, data));
    start = end;
  }
  return slots;
}

/// Everything recorded in [slots], combined.
Bucket totalOf(List<Slot> slots) {
  final total = Bucket(
    slots.isEmpty ? DateTime.fromMillisecondsSinceEpoch(0) : slots.first.start,
  );
  for (final slot in slots) {
    final data = slot.data;
    if (data != null) total.merge(data);
  }
  return total;
}

/// A run of intervals in which a reading went past a limit.
class Excursion {
  const Excursion(this.start, this.end, this.lowest, this.highest);

  final DateTime start;
  final DateTime end;

  /// Lowest value below the lower limit, if it was crossed.
  final double? lowest;

  /// Highest value above the upper limit, if it was crossed.
  final double? highest;
}

/// Groups neighbouring slots whose readings are below [low] or above [high].
List<Excursion> excursions(
  List<Slot> slots,
  Metric metric, {
  num? low,
  num? high,
}) {
  final result = <Excursion>[];
  Excursion? open;

  for (final slot in slots) {
    final stat = slot.data?[metric];
    final under = stat != null && low != null && stat.min < low;
    final over = stat != null && high != null && stat.max > high;
    final current = open;
    final apart =
        current != null && slot.start.difference(current.end) > kSampleGap;
    if (current != null && (apart || !(under || over))) {
      result.add(current);
      open = null;
    }
    if (stat == null || !(under || over)) continue;

    final previous = open;
    var lowest = previous?.lowest;
    var highest = previous?.highest;
    if (under && (lowest == null || stat.min < lowest)) lowest = stat.min;
    if (over && (highest == null || stat.max > highest)) highest = stat.max;
    open = Excursion(previous?.start ?? slot.start, slot.end, lowest, highest);
  }
  final last = open;
  if (last != null) result.add(last);
  return result;
}
