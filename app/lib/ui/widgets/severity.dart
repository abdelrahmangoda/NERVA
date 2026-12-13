import 'package:flutter/material.dart';

import '../../models/telemetry.dart';
import '../../theme/app_theme.dart';

/// How serious something is. Each level has a colour, an icon and a word, so
/// colour is never the only signal.
enum Severity {
  critical('EMERGENCY', Icons.error_rounded),
  warning('WARNING', Icons.warning_amber_rounded),
  safe('SAFE', Icons.verified_user_outlined),
  info('INFO', Icons.info_outline_rounded),
  unknown('UNKNOWN', Icons.shield_outlined);

  const Severity(this.label, this.icon);

  final String label;
  final IconData icon;

  static Severity of(RiskLevel risk) => switch (risk) {
    RiskLevel.emergency => Severity.critical,
    RiskLevel.warning => Severity.warning,
    RiskLevel.low => Severity.safe,
    RiskLevel.unknown => Severity.unknown,
  };

  Color color(VitaPalette palette) => switch (this) {
    Severity.critical => palette.danger,
    Severity.warning => palette.warning,
    Severity.safe => palette.success,
    Severity.info => palette.info,
    Severity.unknown => palette.unknown,
  };
}

/// A small solid label such as WARNING.
class SeverityBadge extends StatelessWidget {
  const SeverityBadge(this.severity, {super.key});

  final Severity severity;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: severity.color(palette),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Text(
          severity.label,
          style: TextStyle(
            color: palette.onSeverity,
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
          ),
        ),
      ),
    );
  }
}

/// An icon on a soft tile of the severity colour.
class SeverityIcon extends StatelessWidget {
  const SeverityIcon(this.severity, {super.key, this.icon, this.size = 40});

  final Severity severity;

  /// Replaces the level's own icon, for example for a manual SOS.
  final IconData? icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = severity.color(context.palette);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(icon ?? severity.icon, color: color, size: size * 0.56),
    );
  }
}
