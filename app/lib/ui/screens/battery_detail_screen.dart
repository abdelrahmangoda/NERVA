import 'package:flutter/material.dart';

import '../../connection/monitor_controller.dart';
import '../../theme/app_theme.dart';
import '../format.dart';
import '../widgets/cards.dart';
import '../widgets/detail_scaffold.dart';
import '../widgets/line_chart.dart';

class BatteryDetailScreen extends StatelessWidget {
  const BatteryDetailScreen({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Battery',
    builder: (context, app) {
      final palette = context.palette;
      final monitor = app.monitor;
      final battery = monitor.current?.battery;
      final samples = monitor.history.samples;
      final hasHistory = samples.any((sample) => sample.battery != null);
      final lastUpdate = monitor.lastDeviceUpdate;
      final power = monitor.simulating
          ? 'Simulated device'
          : monitor.live
          ? 'On and reporting'
          : monitor.mode == MonitorMode.idle
          ? 'Not connected'
          : 'No response from device';
      return [
        NotLiveNotice(app: app),
        MetricCard(
          label: 'Charge',
          value: battery?.toString(),
          unit: '%',
          icon: Icons.battery_std,
          color: palette.battery,
        ),
        if (battery != null) ...[
          kGap,
          LinearProgressIndicator(
            value: battery / 100,
            minHeight: 10,
            borderRadius: BorderRadius.circular(8),
            color: battery <= 20 ? palette.danger : palette.battery,
            backgroundColor: palette.cardAlt,
          ),
        ],
        kGap,
        VitaCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InfoRow(
                icon: Icons.power_settings_new,
                label: 'Device power status',
                value: power,
              ),
              const InfoRow(
                icon: Icons.bolt,
                label: 'Charging state',
                value: 'Unavailable (not part of the telemetry contract)',
              ),
              InfoRow(
                icon: Icons.update,
                label: 'Last device update',
                value: lastUpdate == null
                    ? 'Never'
                    : dateTimeLabel(lastUpdate),
              ),
            ],
          ),
        ),
        if (hasHistory) ...[
          kGap,
          VitaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionTitle('Charge history'),
                LiveLineChart(
                  height: 160,
                  minSpan: 20,
                  floor: 0,
                  ceiling: 100,
                  semanticLabel: 'Battery charge history chart in percent',
                  times: [for (final sample in samples) sample.timestamp],
                  series: [
                    ChartSeries('Battery', palette.battery, [
                      for (final sample in samples) sample.battery?.toDouble(),
                    ]),
                  ],
                ),
              ],
            ),
          ),
        ],
      ];
    },
  );
}
