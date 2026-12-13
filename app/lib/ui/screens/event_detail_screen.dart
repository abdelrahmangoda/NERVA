import 'package:flutter/material.dart';

import '../../models/safety_event.dart';
import '../../theme/app_theme.dart';
import '../format.dart';
import '../widgets/cards.dart';
import '../widgets/detail_scaffold.dart';
import '../widgets/severity.dart';

class EventDetailScreen extends StatelessWidget {
  const EventDetailScreen({super.key, required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Event details',
    builder: (context, app) {
      final event = app.emergency.byId(eventId);
      if (event == null) {
        return const [
          VitaCard(child: Text('This event is no longer available.')),
        ];
      }
      final severity = Severity.of(event.risk);
      return [
        VitaCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  SeverityIcon(
                    severity,
                    icon: event.manual ? Icons.sos : null,
                    size: 46,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SeverityBadge(severity),
                        const SizedBox(height: 6),
                        Text(
                          event.title,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '${dateTimeLabel(event.time)} • '
                '${event.aquatic ? 'Aquatic' : 'Land'}'
                '${event.simulated ? ' • SIMULATED' : ''}',
                style: TextStyle(color: context.palette.muted),
              ),
              const SizedBox(height: 12),
              Text(event.details),
              const Divider(height: 28),
              InfoRow(
                icon: Icons.send_outlined,
                label: 'Emergency message',
                value: event.delivery.label,
              ),
              InfoRow(
                icon: Icons.task_alt,
                label: 'Response',
                value: event.response.label,
              ),
              if (event.response != EventResponse.resolved)
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.tonal(
                    onPressed: () => app.emergency.advance(event),
                    child: Text(
                      event.response == EventResponse.open
                          ? 'Acknowledge'
                          : 'Mark resolved',
                    ),
                  ),
                ),
            ],
          ),
        ),
        kGap,
        Text(
          'Values are those recorded at the time of the event.',
          style: TextStyle(color: context.palette.muted),
        ),
      ];
    },
  );
}
