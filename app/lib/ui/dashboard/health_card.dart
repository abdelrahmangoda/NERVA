import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../health/status.dart';
import '../../theme/app_theme.dart';
import '../icons/app_icon.dart';
import 'dash_card.dart';

/// The wide status card at the top of the dashboard.
class HealthCard extends StatelessWidget {
  const HealthCard({super.key, required this.status, this.action});

  final HealthStatus status;

  /// Shown under the description, for example to reset an SOS.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final level = status.level;
    // Severity colours, not the brand colour, mark a warning or emergency.
    final (start, end) = switch (level) {
      HealthLevel.critical => (palette.emergencyFill, palette.emergencyPressed),
      HealthLevel.warning => (
        const Color(0xFFB45309),
        const Color(0xFF92400E),
      ),
      _ => (palette.hero, palette.heroEnd),
    };
    final urgent =
        level == HealthLevel.critical || level == HealthLevel.warning;
    // The emergency card shares the SOS button's text colour.
    final onUrgent = level == HealthLevel.critical
        ? palette.onEmergency
        : Colors.white;
    final title = urgent ? onUrgent : palette.onHero;
    final detail = urgent ? onUrgent : palette.onHeroMuted;
    final unavailable = level == HealthLevel.unavailable;
    final ring = urgent ? onUrgent : palette.heroAccent;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(kDashRadius),
        boxShadow: [
          BoxShadow(
            color: palette.shadow,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(kDashRadius),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [start, end],
            ),
          ),
          child: CustomPaint(
            painter: _WavePainter(ring.withValues(alpha: 0.055)),
            child: Container(
              constraints: const BoxConstraints(minHeight: 94),
              padding: const EdgeInsets.fromLTRB(21, 10, 25, 10),
              child: Row(
                children: [
                  _Badge(level: level, background: start),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Health Status',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: detail,
                          ),
                        ),
                        Text(
                          level.title,
                          key: const Key('health-title'),
                          style: TextStyle(
                            fontSize: 23,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                            color: title,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          status.description,
                          style: TextStyle(fontSize: 11, color: detail),
                        ),
                        ?action,
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  ExcludeSemantics(
                    child: SizedBox.square(
                      dimension: 72,
                      child: CustomPaint(
                        painter: _RingPainter(ring, faded: unavailable),
                        child: Center(
                          child: AppIcon(
                            AppGlyph.heartPulse,
                            size: 30,
                            color: unavailable
                                ? ring.withValues(alpha: 0.45)
                                : ring,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.level, required this.background});

  final HealthLevel level;
  final Color background;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return switch (level) {
      HealthLevel.normal => AppIcon(
        AppGlyph.checkBadge,
        size: 30,
        color: palette.heroAccent,
        accent: background,
      ),
      HealthLevel.warning => const AppIcon(
        AppGlyph.alertTriangle,
        size: 30,
        color: Colors.white,
      ),
      HealthLevel.critical => AppIcon(
        AppGlyph.alertCircle,
        size: 30,
        color: palette.onEmergency,
      ),
      // Grey for unknown, so it never reads as healthy.
      HealthLevel.unavailable => Container(
        width: 28,
        height: 28,
        decoration: const BoxDecoration(
          color: Color(0xFF8B8B93),
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Container(width: 12, height: 3, color: Colors.white),
      ),
    };
  }
}

/// The status emblem of the design: a ring in three strengths. It is not a
/// gauge and carries no number.
class _RingPainter extends CustomPainter {
  const _RingPainter(this.color, {required this.faded});

  final Color color;
  final bool faded;

  @override
  void paint(Canvas canvas, Size size) {
    const width = 7.0;
    final rect = (Offset.zero & size).deflate(width / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.2);
    canvas.drawArc(rect, 0, math.pi * 2, false, paint);
    if (faded) return;
    canvas
      ..drawArc(
        rect,
        -math.pi / 2,
        math.pi * 0.62,
        false,
        paint..color = color.withValues(alpha: 0.42),
      )
      ..drawArc(rect, math.pi / 2, math.pi, false, paint..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.color != color || old.faded != faded;
}

/// The soft waves along the bottom of the card.
class _WavePainter extends CustomPainter {
  const _WavePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()..color = color;
    canvas
      ..drawPath(
        Path()
          ..moveTo(0, h * 0.78)
          ..cubicTo(w * 0.12, h * 0.70, w * 0.22, h * 0.96, w * 0.38, h * 0.90)
          ..cubicTo(w * 0.55, h * 0.83, w * 0.60, h * 0.66, w * 0.70, h * 0.73)
          ..cubicTo(w * 0.82, h * 0.82, w * 0.90, h * 0.90, w, h * 0.74)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close(),
        paint,
      )
      ..drawPath(
        Path()
          ..moveTo(0, h * 0.94)
          ..cubicTo(w * 0.18, h * 0.80, w * 0.34, h * 1.02, w * 0.52, h * 0.94)
          ..cubicTo(w * 0.70, h * 0.84, w * 0.84, h * 1.02, w, h * 0.90)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close(),
        paint,
      );
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.color != color;
}
