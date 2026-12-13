import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A tiny trend line without axes. Null values leave a gap.
class Sparkline extends StatelessWidget {
  const Sparkline({super.key, required this.values, required this.color});

  final List<double?> values;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: const Size(double.infinity, 28),
      painter: _SparklinePainter(values, color),
    ),
  );
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter(this.values, this.color);

  final List<double?> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final present = values.whereType<double>().toList();
    if (present.length < 2) return;
    final low = present.reduce(math.min);
    final high = present.reduce(math.max);
    final step = size.width / math.max(1, values.length - 1);
    final path = Path();
    var drawing = false;
    for (var i = 0; i < values.length; i++) {
      final value = values[i];
      if (value == null) {
        drawing = false;
        continue;
      }
      // A flat series sits in the middle.
      final height = high == low ? 0.5 : (value - low) / (high - low);
      final x = i * step;
      final y = size.height - 2 - height * (size.height - 4);
      if (drawing) {
        path.lineTo(x, y);
      } else {
        path.moveTo(x, y);
      }
      drawing = true;
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_SparklinePainter oldDelegate) => true;
}
