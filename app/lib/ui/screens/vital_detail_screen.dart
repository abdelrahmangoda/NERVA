import 'package:flutter/material.dart';

import '../../models/telemetry.dart';
import '../../telemetry/telemetry_history.dart';
import '../../theme/app_theme.dart';
import '../format.dart';
import '../widgets/cards.dart';
import '../widgets/detail_scaffold.dart';
import '../widgets/line_chart.dart';

/// Current value, history and summary for heart rate or SpO₂.
class VitalDetailScreen extends StatelessWidget {
  const VitalDetailScreen._({
    super.key,
    required this.title,
    required this.unit,
    required this.read,
    required this.color,
    required this.minSpan,
    this.ceiling,
  });

  const VitalDetailScreen.heartRate({Key? key})
    : this._(
        key: key,
        title: 'Heart rate',
        unit: 'BPM',
        read: _heartRate,
        color: _heartRateColor,
        minSpan: 20,
      );

  const VitalDetailScreen.spo2({Key? key})
    : this._(
        key: key,
        title: 'Blood oxygen (SpO₂)',
        unit: '%',
        read: _spo2,
        color: _spo2Color,
        minSpan: 8,
        ceiling: 100,
      );

  final String title;
  final String unit;
  final int? Function(Telemetry sample) read;
  final Color Function(VitaPalette palette) color;
  final double minSpan;
  final double? ceiling;

  static int? _heartRate(Telemetry sample) => sample.heartRate;
  static int? _spo2(Telemetry sample) => sample.spo2;
  static Color _heartRateColor(VitaPalette palette) => palette.heartRate;
  static Color _spo2Color(VitaPalette palette) => palette.spo2;

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: title,
    builder: (context, app) {
      final palette = context.palette;
      final line = color(palette);
      final current = app.monitor.current;
      final value = current == null ? null : read(current);
      final samples = app.monitor.history.samples;
      final readings = [
        for (final sample in samples)
          if (read(sample) != null) sample,
      ];
      final stats = SeriesStats.of(readings.map(read));
      return [
        NotLiveNotice(app: app),
        MetricCard(
          label: 'Current',
          value: value?.toString(),
          unit: unit,
          icon: Icons.monitor_heart_outlined,
          color: line,
        ),
        kGap,
        if (stats == null)
          const VitaCard(child: Text('No readings recorded yet.'))
        else ...[
          ResponsiveGrid(
            wideColumns: 3,
            children: [
              _Stat('Minimum', '${stats.min} $unit'),
              _Stat('Average', '${stats.average.toStringAsFixed(1)} $unit'),
              _Stat('Maximum', '${stats.max} $unit'),
            ],
          ),
          kGap,
          VitaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionTitle('History'),
                LiveLineChart(
                  height: 200,
                  minSpan: minSpan,
                  floor: 0,
                  ceiling: ceiling,
                  semanticLabel: '$title history chart in $unit',
                  times: [for (final sample in samples) sample.timestamp],
                  series: [
                    ChartSeries(title, line, [
                      for (final sample in samples) read(sample)?.toDouble(),
                    ]),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '${stats.count} readings • '
                  '${dateTimeLabel(readings.first.timestamp)} to '
                  '${dateTimeLabel(readings.last.timestamp)}',
                  style: TextStyle(color: palette.muted, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
        kGap,
        Text(
          'Wearable readings are not medical measurements.',
          style: TextStyle(color: palette.muted),
        ),
      ];
    },
  );
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => VitaCard(
    tinted: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: context.palette.muted)),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}
