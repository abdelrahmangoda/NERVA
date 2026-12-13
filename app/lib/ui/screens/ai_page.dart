import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../models/telemetry.dart';
import '../../theme/app_theme.dart';
import '../format.dart';
import '../widgets/cards.dart';
import '../widgets/severity.dart';

/// Shows whatever a model reported. Runs automatically; there is nothing to
/// start and nothing is predicted by the app itself.
class AiPage extends StatelessWidget {
  const AiPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return ListenableBuilder(
      listenable: app.monitor,
      builder: (context, _) {
        final palette = context.palette;
        final monitor = app.monitor;
        final sample = monitor.current;
        final result = monitor.prediction;
        final risk = result?.risk ?? RiskLevel.unknown;
        final confidence = result?.confidence;
        final last = monitor.lastPrediction;
        final source = monitor.simulating ? 'Simulated' : 'Device-reported';

        final availability = result != null
            ? (monitor.simulating
                  ? 'Simulated results (no real model)'
                  : 'Results arriving from the device')
            : sample != null
            ? 'Awaiting model integration'
            : 'Unavailable';

        final fall = result == null
            ? 'Unavailable'
            : result.reportsFall
            ? '$source possible fall'
            : 'No fall status reported';

        final aquatic = sample == null
            ? 'Unavailable'
            : !sample.aquatic
            ? 'Standby (land mode)'
            : risk == RiskLevel.unknown
            ? 'Awaiting model integration'
            : '$source risk: ${risk.wire}';

        final fusion = risk == RiskLevel.unknown
            ? 'Unavailable'
            : monitor.simulating
            ? 'Simulated (no sensor fusion running)'
            : 'Device supplies a risk level; fusion not verified by the app';

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PageHeading(
              title: 'AI monitoring',
              subtitle: 'Updates automatically with each sample',
            ),
            VitaCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  InfoRow(
                    icon: Icons.psychology_outlined,
                    label: 'Model availability',
                    value: availability,
                  ),
                  InfoRow(
                    icon: Icons.directions_walk,
                    color: palette.activity,
                    label: 'Activity recognition',
                    value: result?.activity ?? 'Unavailable',
                  ),
                  InfoRow(
                    icon: Icons.personal_injury_outlined,
                    color: result?.reportsFall == true ? palette.warning : null,
                    label: 'Fall detection status',
                    value: fall,
                  ),
                  InfoRow(
                    icon: Icons.pool,
                    color: palette.spo2,
                    label: 'Aquatic safety assessment',
                    value: aquatic,
                  ),
                  InfoRow(
                    icon: Icons.device_hub,
                    label: 'Sensor fusion status',
                    value: fusion,
                  ),
                  InfoRow(
                    icon: Severity.of(risk).icon,
                    color: riskColor(context, risk),
                    label: 'Risk classification',
                    value: risk == RiskLevel.unknown ? 'Unavailable' : risk.wire,
                  ),
                  InfoRow(
                    icon: Icons.percent,
                    label: 'Model confidence',
                    value: confidence == null
                        ? 'Not provided'
                        : '${(confidence * 100).toStringAsFixed(0)}%',
                  ),
                  InfoRow(
                    icon: Icons.update,
                    label: 'Last inference received',
                    value: last == null
                        ? 'None yet'
                        : dateTimeLabel(last.timestamp),
                  ),
                ],
              ),
            ),
            kGap,
            Text(
              'No model runs inside the app. Results are not a medical diagnosis.',
              style: TextStyle(color: palette.muted),
            ),
          ],
        );
      },
    );
  }
}
