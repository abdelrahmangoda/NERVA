import 'package:flutter/material.dart';

import '../../telemetry/telemetry_history.dart';
import '../../theme/app_theme.dart';
import '../widgets/cards.dart';
import '../widgets/detail_scaffold.dart';
import '../widgets/gyro_panel.dart';

class GyroscopeDetailScreen extends StatelessWidget {
  const GyroscopeDetailScreen({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Gyroscope',
    builder: (context, app) {
      final palette = context.palette;
      final samples = app.monitor.history.recent(
        120,
        within: const Duration(minutes: 10),
      );
      final gyros = [
        for (final sample in samples)
          if (sample.motion.gyro != null) sample.motion.gyro!,
      ];
      final axes = [
        ('X axis', palette.axisX, gyros.map((g) => g.x)),
        ('Y axis', palette.axisY, gyros.map((g) => g.y)),
        ('Z axis', palette.axisZ, gyros.map((g) => g.z)),
      ];
      return [
        NotLiveNotice(app: app),
        VitaCard(
          child: GyroPanel(
            samples: samples,
            current: app.monitor.current?.motion.gyro,
            chartHeight: 280,
            window: 120,
          ),
        ),
        const SectionTitle('Range of recent readings'),
        if (gyros.isEmpty)
          const VitaCard(child: Text('No gyroscope readings recorded yet.'))
        else
          VitaCard(
            child: Column(
              children: [
                for (final (label, color, values) in axes)
                  Builder(
                    builder: (context) {
                      final stats = SeriesStats.of(values)!;
                      return InfoRow(
                        icon: Icons.rotate_right,
                        color: color,
                        label: label,
                        value:
                            'Min ${stats.min.toStringAsFixed(1)} • '
                            'Max ${stats.max.toStringAsFixed(1)} • '
                            'Avg ${stats.average.toStringAsFixed(1)} °/s',
                      );
                    },
                  ),
              ],
            ),
          ),
      ];
    },
  );
}
