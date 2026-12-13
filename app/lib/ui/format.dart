import 'package:flutter/material.dart';

import '../history/history_period.dart';
import '../models/telemetry.dart';
import '../theme/app_theme.dart';

const List<String> _weekdays = [
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

const List<String> _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String _two(int value) => value.toString().padLeft(2, '0');

String hourLabel(DateTime time) => '${_two(time.hour)}:${_two(time.minute)}';

String clockLabel(DateTime time) => '${hourLabel(time)}:${_two(time.second)}';

String dateLabel(DateTime time) =>
    '${_two(time.day)}/${_two(time.month)}/${time.year}';

String dateTimeLabel(DateTime time) =>
    '${dateLabel(time)} ${clockLabel(time)}';

String weekdayLabel(DateTime time) => _weekdays[time.weekday - 1];

/// For example "14 Dec".
String shortDate(DateTime time) =>
    '${time.day} ${_months[time.month - 1].substring(0, 3)}';

String durationLabel(Duration duration) {
  if (duration.inSeconds < 60) return '${duration.inSeconds} s';
  if (duration.inMinutes < 60) {
    return '${duration.inMinutes} min ${duration.inSeconds % 60} s';
  }
  return '${duration.inHours} h ${duration.inMinutes % 60} min';
}

/// Title of a period in the navigator.
String periodLabel(Period period, DateTime now) {
  final start = period.start;
  switch (period.range) {
    case HistoryRange.live:
      return 'Live';
    case HistoryRange.day:
      if (period.contains(now)) return 'Today, ${shortDate(start)}';
      return '${weekdayLabel(start)} ${shortDate(start)} ${start.year}';
    case HistoryRange.week:
      final last = DateTime(start.year, start.month, start.day + 6);
      return '${shortDate(start)} – ${shortDate(last)} ${last.year}';
    case HistoryRange.month:
      return '${_months[start.month - 1]} ${start.year}';
    case HistoryRange.year:
      return '${start.year}';
  }
}

/// The exact time or interval a chart point stands for.
String slotLabel(Slot slot) {
  final start = slot.start;
  final length = slot.end.difference(start);
  if (length == Duration.zero) {
    return '${shortDate(start)}, ${clockLabel(start)}';
  }
  if (length > const Duration(days: 27)) {
    return '${_months[start.month - 1]} ${start.year}';
  }
  final date = '${weekdayLabel(start)} ${shortDate(start)}';
  if (length > const Duration(hours: 20)) return date;
  return '$date, ${hourLabel(start)}–${hourLabel(slot.end)}';
}

/// A label on a chart's time axis.
class AxisTick {
  const AxisTick(this.time, this.label);

  final DateTime time;
  final String label;
}

List<AxisTick> axisTicks(Period period) {
  final start = period.start;
  switch (period.range) {
    case HistoryRange.live:
      final half = period.end.difference(start) ~/ 2;
      return [
        for (final time in [start, start.add(half), period.end])
          AxisTick(time, hourLabel(time)),
      ];
    case HistoryRange.day:
      return [
        for (var hour = 0; hour < 24; hour += 6)
          AxisTick(
            DateTime(start.year, start.month, start.day, hour),
            '${_two(hour)}:00',
          ),
      ];
    case HistoryRange.week:
      return [
        for (var i = 0; i < 7; i++)
          AxisTick(
            DateTime(start.year, start.month, start.day + i, 12),
            weekdayLabel(DateTime(start.year, start.month, start.day + i)),
          ),
      ];
    case HistoryRange.month:
      return [
        for (var day = 1; day <= 29; day += 7)
          if (DateTime(start.year, start.month, day).month == start.month)
            AxisTick(DateTime(start.year, start.month, day, 12), '$day'),
      ];
    case HistoryRange.year:
      return [
        for (var month = 1; month <= 12; month++)
          AxisTick(
            DateTime(start.year, month, 15),
            _months[month - 1].substring(0, 1),
          ),
      ];
  }
}

Color riskColor(BuildContext context, RiskLevel risk) {
  final palette = context.palette;
  return switch (risk) {
    RiskLevel.emergency => palette.danger,
    RiskLevel.warning => palette.warning,
    RiskLevel.low => palette.success,
    RiskLevel.unknown => palette.muted,
  };
}

/// A steady colour for each reported activity.
Color activityColor(BuildContext context, String activity) {
  final palette = context.palette;
  final name = activity.toLowerCase();
  if (name.contains('fall') || name.contains('distress')) return palette.danger;
  if (name.contains('walk')) return palette.activity;
  if (name.contains('run')) return palette.battery;
  if (name.contains('swim')) return palette.spo2;
  if (name.contains('inact') || name.contains('rest')) return palette.muted;
  final others = [palette.accent, palette.heartRate, palette.axisZ];
  final code = name.codeUnits.fold<int>(0, (sum, unit) => sum + unit);
  return others[code % others.length];
}
