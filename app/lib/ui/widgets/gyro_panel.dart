import 'package:flutter/material.dart';

import '../../models/telemetry.dart';
import '../../theme/app_theme.dart';
import 'line_chart.dart';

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

/// Compact rolling three-line chart for the dashboard.
class GyroPanel extends StatelessWidget {
  const GyroPanel({
    super.key,
    required this.samples,
    required this.current,
    required this.chartHeight,
    required this.window,
  });

  /// Recent samples, oldest first.
  final List<Telemetry> samples;
  final Axes? current;
  final double chartHeight;
  final int window;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final axes = [
      ('X', palette.axisX, (Axes a) => a.x),
      ('Y', palette.axisY, (Axes a) => a.y),
      ('Z', palette.axisZ, (Axes a) => a.z),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GyroValues(current: current),
        const SizedBox(height: 10),
        LiveLineChart(
          height: chartHeight,
          window: window,
          symmetric: true,
          minSpan: 10,
          semanticLabel:
              'Angular velocity chart for the X, Y and Z axes in degrees per second',
          times: [for (final sample in samples) sample.timestamp],
          series: [
            for (final (label, color, select) in axes)
              ChartSeries(label, color, [
                for (final sample in samples)
                  sample.motion.gyro == null
                      ? null
                      : select(sample.motion.gyro!),
              ]),
          ],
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
