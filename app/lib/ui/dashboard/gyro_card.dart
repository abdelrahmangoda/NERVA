import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/telemetry.dart';
import '../../theme/app_theme.dart';
import '../icons/app_icon.dart';
import '../widgets/gyro_3d_model.dart';
import 'dash_card.dart';

/// X, Y and Z angular velocity with a small chart of the last minute. The axes
/// differ by line style as well as shade.
class GyroCard extends StatelessWidget {
  const GyroCard({
    super.key,
    required this.current,
    this.motion,
    required this.samples,
    required this.onTap,
  });

  /// Live reading, or null when the gyroscope is not reporting.
  final Axes? current;
  final MotionSample? motion;

  /// Readings of the last minute, oldest first.
  final List<Telemetry> samples;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final axes = [
      ('X', palette.axisX, current?.x, (Axes a) => a.x),
      ('Y', palette.axisY, current?.y, (Axes a) => a.y),
      ('Z', palette.axisZ, current?.z, (Axes a) => a.z),
    ];
    return DashCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(12, 11, 10, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AppIcon(AppGlyph.gyroscope, size: 14, color: palette.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Gyroscope',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: palette.text,
                  ),
                ),
              ),
              Text(
                '°/s',
                style: TextStyle(fontSize: 9.5, color: palette.muted),
              ),
              const SizedBox(width: 5),
              AppIcon(AppGlyph.chevronRight, size: 13, color: palette.text),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (var i = 0; i < axes.length; i++)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          SizedBox(
                            width: 12,
                            height: 6,
                            child: CustomPaint(
                              painter: _KeyPainter(axes[i].$2, i),
                            ),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            axes[i].$1,
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: palette.text,
                            ),
                          ),
                        ],
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          axes[i].$3?.toStringAsFixed(1) ?? '—',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: axes[i].$3 == null
                                ? palette.muted
                                : palette.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: Semantics(
                    label: 'Angular velocity chart for the X, Y and Z axes',
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _GyroPainter(
                          values: [
                            for (final axis in axes)
                              [
                                for (final sample in samples)
                                  sample.motion.gyro == null
                                      ? null
                                      : axis.$4(sample.motion.gyro!),
                              ],
                          ],
                          colors: [for (final axis in axes) axis.$2],
                          baseline: palette.border,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Gyro3DView(motion: motion ?? MotionSample(gyro: current), compact: true),
            ],
          ),
        ],
      ),
    );
  }
}

/// Draws [path] solid (0), dashed (1) or dotted (2).
void _strokeStyled(Canvas canvas, Path path, Color color, int style) {
  final paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = style == 0 ? 1.8 : 1.5
    ..strokeCap = StrokeCap.round
    ..color = color;
  if (style == 0) {
    canvas.drawPath(path, paint);
    return;
  }
  final dash = style == 1 ? 4.0 : 0.6;
  const gap = 3.0;
  for (final metric in path.computeMetrics()) {
    for (var at = 0.0; at < metric.length; at += dash + gap) {
      canvas.drawPath(
        metric.extractPath(at, math.min(at + dash, metric.length)),
        paint,
      );
    }
  }
}

class _KeyPainter extends CustomPainter {
  const _KeyPainter(this.color, this.style);

  final Color color;
  final int style;

  @override
  void paint(Canvas canvas, Size size) => _strokeStyled(
    canvas,
    Path()
      ..moveTo(0, size.height / 2)
      ..lineTo(size.width, size.height / 2),
    color,
    style,
  );

  @override
  bool shouldRepaint(_KeyPainter old) => old.color != color;
}

class _GyroPainter extends CustomPainter {
  const _GyroPainter({
    required this.values,
    required this.colors,
    required this.baseline,
  });

  final List<List<double?>> values;
  final List<Color> colors;
  final Color baseline;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.height / 2;
    canvas.drawLine(
      Offset(0, middle),
      Offset(size.width, middle),
      Paint()..color = baseline,
    );
    var peak = 10.0;
    for (final series in values) {
      for (final value in series.nonNulls) {
        peak = math.max(peak, value.abs());
      }
    }
    for (var axis = 0; axis < values.length; axis++) {
      final series = values[axis];
      if (series.length < 2) continue;
      final path = Path();
      var drawing = false;
      for (var i = 0; i < series.length; i++) {
        final value = series[i];
        if (value == null) {
          drawing = false;
          continue;
        }
        final x = size.width * i / (series.length - 1);
        final y = middle - value / peak * (middle - 2);
        if (drawing) {
          path.lineTo(x, y);
        } else {
          path.moveTo(x, y);
          drawing = true;
        }
      }
      _strokeStyled(canvas, path, colors[axis], axis);
    }
  }

  @override
  bool shouldRepaint(_GyroPainter old) => true;
}
