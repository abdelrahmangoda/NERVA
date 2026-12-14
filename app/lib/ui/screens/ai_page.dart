import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../health/movement.dart';
import '../../health/status.dart';
import '../../models/telemetry.dart';
import '../../theme/app_theme.dart';
import '../format.dart';
import '../widgets/cards.dart';
import '../widgets/severity.dart';

/// Where a result on this page comes from.
enum _Origin {
  actual('From device'),
  simulated('Simulated'),
  unavailable('Unavailable');

  const _Origin(this.label);
  final String label;
}

/// What is monitored and where each answer comes from. No model runs in the
/// app and the app predicts nothing itself.
class AiPage extends StatelessWidget {
  const AiPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([app.monitor, app.settings]),
      builder: (context, _) {
        final palette = context.palette;
        final monitor = app.monitor;
        final settings = app.settings;
        final sample = monitor.current;
        final result = monitor.prediction;
        final risk = result?.risk ?? RiskLevel.unknown;
        final confidence = result?.confidence;
        final last = monitor.lastPrediction;
        final live = monitor.simulating ? _Origin.simulated : _Origin.actual;

        final availability = result != null
            ? (monitor.simulating
                  ? 'Simulated results (no real model)'
                  : 'Results arriving from the device')
            : sample != null
            ? 'Awaiting model integration'
            : 'Unavailable';

        // Heart rate and SpO₂ are only compared with the user's own limits.
        (String, _Origin) limit(int? value, int? low, int? high) {
          if (value == null) return ('No reading', _Origin.unavailable);
          return switch (limitState(value, low, high)) {
            LimitState.notSet => ('No limit set by you', _Origin.unavailable),
            LimitState.within => ('Within your limit', live),
            LimitState.above => ('Above your limit', live),
            LimitState.below => ('Below your limit', live),
          };
        }

        // An activity label can say that something was noticed, never that
        // nothing was.
        (String, _Origin) labelled(MovementType type) {
          final activity = sample?.activity;
          if (activity != null && MovementType.of(activity) == type) {
            return (activity, live);
          }
          return ('No report', _Origin.unavailable);
        }

        final fall = fallState(sample);
        const none = ('No predictive model integrated', _Origin.unavailable);
        final capabilities = <(IconData, String, (String, _Origin))>[
          (
            Icons.favorite_border,
            'Abnormal heart rate',
            limit(
              sample?.heartRate,
              settings.heartRateLow,
              settings.heartRateHigh,
            ),
          ),
          (Icons.air, 'Low SpO₂', limit(sample?.spo2, settings.spo2Low, null)),
          (
            Icons.personal_injury_outlined,
            'Falls',
            (
              fall.label,
              fall == FallState.unavailable ? _Origin.unavailable : live,
            ),
          ),
          (
            Icons.directions_run,
            'Abnormal movement',
            labelled(MovementType.abnormal),
          ),
          (
            Icons.hourglass_empty,
            'Prolonged inactivity',
            labelled(MovementType.inactivity),
          ),
          (
            Severity.of(risk).icon,
            'Combined risk level',
            risk == RiskLevel.unknown
                ? ('Not reported', _Origin.unavailable)
                : (risk.wire, live),
          ),
          (Icons.trending_up, 'Predictive risk', none),
          (Icons.notification_important_outlined, 'Early warnings', none),
          (
            Icons.person_outline,
            'Personalisation',
            (
              'Future feature. Your profile is not used by any model.',
              _Origin.unavailable,
            ),
          ),
        ];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PageHeading(
              title: 'AI monitoring',
              subtitle: 'Updates automatically with each sample',
            ),
            AppCard(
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
            const SectionTitle('Monitoring coverage'),
            AppCard(
              child: Column(
                children: [
                  for (final (icon, title, (value, origin)) in capabilities)
                    Padding(
                      key: Key('ai-$title'),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(icon, size: 22, color: palette.accent),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  value,
                                  style: TextStyle(color: palette.muted),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            origin.label,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: switch (origin) {
                                _Origin.actual => palette.success,
                                _Origin.simulated => palette.warning,
                                _Origin.unavailable => palette.unknown,
                              },
                            ),
                          ),
                        ],
                      ),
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
