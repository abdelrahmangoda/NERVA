import 'package:flutter/material.dart';

import '../../models/telemetry.dart';
import '../../theme/app_theme.dart';

/// Current X/Y/Z angular velocity side by side.
class GyroValues extends StatelessWidget {
  const GyroValues({super.key, required this.current});

  /// Live reading, or null when the gyroscope is not reporting.
  final Axes? current;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      children: [
        for (final (label, color, value) in [
          ('X', palette.axisX, current?.x),
          ('Y', palette.axisY, current?.y),
          ('Z', palette.axisZ, current?.z),
        ])
          Expanded(
            child: _AxisValue(label: label, color: color, value: value),
          ),
      ],
    );
  }
}

class _AxisValue extends StatelessWidget {
  const _AxisValue({
    required this.label,
    required this.color,
    required this.value,
  });

  final String label;
  final Color color;
  final double? value;

  @override
  Widget build(BuildContext context) {
    final muted = context.palette.muted;
    final reading = value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(color: muted)),
          ],
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            reading == null ? '—' : reading.toStringAsFixed(1),
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: reading == null ? muted : color,
            ),
          ),
        ),
        Text('°/s', style: TextStyle(color: muted, fontSize: 12)),
      ],
    );
  }
}
