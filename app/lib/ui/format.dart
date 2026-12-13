import 'package:flutter/material.dart';

import '../models/telemetry.dart';
import '../theme/app_theme.dart';

String _two(int value) => value.toString().padLeft(2, '0');

String clockLabel(DateTime time) =>
    '${_two(time.hour)}:${_two(time.minute)}:${_two(time.second)}';

String dateLabel(DateTime time) =>
    '${_two(time.day)}/${_two(time.month)}/${time.year}';

String dateTimeLabel(DateTime time) =>
    '${dateLabel(time)} ${clockLabel(time)}';

String durationLabel(Duration duration) {
  if (duration.inSeconds < 60) return '${duration.inSeconds} s';
  if (duration.inMinutes < 60) {
    return '${duration.inMinutes} min ${duration.inSeconds % 60} s';
  }
  return '${duration.inHours} h ${duration.inMinutes % 60} min';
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
