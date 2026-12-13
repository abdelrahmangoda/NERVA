import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'bar_chart.dart';

/// Shares of a whole as a ring.
class DonutChart extends StatelessWidget {
  const DonutChart({super.key, required this.parts, required this.center});

  final List<BarPart> parts;
  final String center;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 160,
    height: 160,
    child: CustomPaint(
      painter: _DonutPainter(parts),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    ),
  );
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.parts);

  final List<BarPart> parts;

  @override
  void paint(Canvas canvas, Size size) {
    final total = parts.fold<double>(0, (sum, part) => sum + part.value);
    if (total <= 0) return;
    final rect = (Offset.zero & size).deflate(12);
    var angle = -math.pi / 2;
    for (final part in parts) {
      final sweep = part.value / total * math.pi * 2;
      canvas.drawArc(
        rect,
        angle,
        sweep,
        false,
        Paint()
          ..color = part.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 18,
      );
      angle += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter oldDelegate) => true;
}
