import 'package:flutter/material.dart';

import '../../health/movement.dart';
import '../../health/status.dart';
import '../../theme/app_theme.dart';
import '../format.dart';
import '../navigation.dart';
import '../widgets/cards.dart';
import '../widgets/detail_scaffold.dart';
import '../widgets/event_tile.dart';
import 'event_detail_screen.dart';

/// What the wearable reports about falls. The app detects nothing itself.
class FallDetailScreen extends StatelessWidget {
  const FallDetailScreen({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Fall detection',
    builder: (context, app) {
      final sample = app.monitor.current;
      final state = fallState(sample);
      final falls = [
        for (final event in app.emergency.events(
          simulating: app.monitor.simulating,
        ))
          if (MovementType.of(event.title) == MovementType.fall) event,
      ];
      return [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InfoRow(
                icon: Icons.personal_injury_outlined,
                color:
                    state == FallState.detected || state == FallState.possible
                    ? context.palette.danger
                    : null,
                label: 'Current status',
                value: state.label,
              ),
              InfoRow(
                icon: Icons.sensors,
                label: 'Source',
                value: sample == null
                    ? 'No live data'
                    : sample.fallDetected != null
                    ? "${sample.simulated ? 'Simulated' : "Wearable's"} fall flag"
                    : state == FallState.possible
                    ? 'Activity label'
                    : 'The wearable sends no fall information',
              ),
              InfoRow(
                icon: Icons.update,
                label: 'Last reading',
                value: sample == null
                    ? 'Unavailable'
                    : dateTimeLabel(sample.timestamp),
              ),
            ],
          ),
        ),
        const SectionTitle('Recorded falls'),
        if (falls.isEmpty) const AppCard(child: Text('No falls recorded.')),
        for (final event in falls) ...[
          EventTile(
            event: event,
            title: event.title,
            subtitle: dateTimeLabel(event.time),
            onTap: () {
              app.emergency.review(event);
              openScreen(context, EventDetailScreen(eventId: event.id));
            },
          ),
          kGap,
        ],
        Text(
          'Fall detection depends on the wearable and has not been clinically '
          'validated. "No Fall" only means none is being reported.',
          style: TextStyle(color: context.palette.muted),
        ),
      ];
    },
  );
}
