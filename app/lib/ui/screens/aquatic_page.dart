import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../theme/app_theme.dart';
import '../widgets/cards.dart';
import '../widgets/connection_pill.dart';
import 'dashboard_page.dart';

class AquaticPage extends StatelessWidget {
  const AquaticPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([app.monitor, app.emergency]),
      builder: (context, _) {
        final palette = context.palette;
        final monitor = app.monitor;
        final sample = monitor.current;
        final water = sample?.aquatic == true ? sample : null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PageHeading(
              title: 'Aquatic safety',
              subtitle: 'Depth and submersion monitoring',
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: ConnectionPill(monitor: monitor),
            ),
            kGap,
            VitaCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: AquaticModeTile(monitor: monitor),
            ),
            kGap,
            SafetyStatusCard(app: app),
            kGap,
            ResponsiveGrid(
              wideColumns: 2,
              children: [
                MetricCard(
                  label: 'Depth',
                  value: water?.depth?.toStringAsFixed(1),
                  unit: 'metres',
                  icon: Icons.water,
                  color: palette.spo2,
                ),
                MetricCard(
                  label: 'Submersion',
                  value: water?.submersion?.toString(),
                  unit: 'seconds',
                  icon: Icons.timer_outlined,
                  color: palette.battery,
                ),
              ],
            ),
            kGap,
            Text(
              sample != null && !sample.aquatic
                  ? 'The device is in land mode, so water readings are on standby.'
                  : 'This app is not a drowning detector. Never rely on it in place of a lifeguard.',
              style: TextStyle(color: palette.muted),
            ),
          ],
        );
      },
    );
  }
}
