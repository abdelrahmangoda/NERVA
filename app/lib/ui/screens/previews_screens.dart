import 'package:flutter/material.dart';

import '../../models/safety_event.dart';
import '../format.dart';
import '../navigation.dart';
import '../widgets/cards.dart';
import '../widgets/connection_pill.dart';
import '../widgets/detail_scaffold.dart';
import 'event_detail_screen.dart';

/// Local view of what a lifeguard role could see. There are no accounts or
/// remote monitoring yet.
class LifeguardPreviewScreen extends StatelessWidget {
  const LifeguardPreviewScreen({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Lifeguard view',
    builder: (context, app) {
      final events = app.emergency.events(simulating: app.monitor.simulating);
      final open = events
          .where((event) => event.response != EventResponse.resolved)
          .toList();
      return [
        const VitaCard(
          tinted: true,
          child: Text(
            'Preview only. It shows events on this phone; lifeguard accounts '
            'and remote monitoring are not connected.',
          ),
        ),
        kGap,
        Align(
          alignment: Alignment.centerLeft,
          child: ConnectionPill(monitor: app.monitor),
        ),
        const SectionTitle('Open events'),
        if (open.isEmpty) const VitaCard(child: Text('No open events.')),
        for (final event in open) ...[
          NavTile(
            icon: Icons.warning_amber_rounded,
            color: riskColor(context, event.risk),
            title: event.title,
            subtitle:
                '${event.risk.wire} • ${dateTimeLabel(event.time)} • '
                '${event.response.label}',
            onTap: () {
              app.emergency.review(event);
              openScreen(context, EventDetailScreen(eventId: event.id));
            },
          ),
          kGap,
        ],
      ];
    },
  );
}

/// Integration status for a future administrator role.
class AdminPreviewScreen extends StatelessWidget {
  const AdminPreviewScreen({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Admin view',
    builder: (context, app) => [
      const VitaCard(
        tinted: true,
        child: Text('Preview only. There are no admin accounts or backend.'),
      ),
      kGap,
      VitaCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InfoRow(
              icon: Icons.watch_outlined,
              label: 'Wearable',
              value: connectionSummary(app.monitor),
            ),
            const InfoRow(
              icon: Icons.people_outline,
              label: 'Users and roles',
              value: 'Not implemented',
            ),
            const InfoRow(
              icon: Icons.pool,
              label: 'Pools, zones and underwater gateway',
              value: 'Not connected',
            ),
          ],
        ),
      ),
    ],
  );
}
