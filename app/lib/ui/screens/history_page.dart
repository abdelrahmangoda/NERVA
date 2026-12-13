import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../models/safety_event.dart';
import '../../models/telemetry.dart';
import '../../theme/app_theme.dart';
import '../format.dart';
import '../navigation.dart';
import '../widgets/cards.dart';
import 'event_detail_screen.dart';

enum _TypeFilter {
  all('All'),
  warnings('Warnings'),
  emergencies('Emergencies'),
  sos('Manual SOS');

  const _TypeFilter(this.label);
  final String label;

  bool matches(SafetyEvent event) => switch (this) {
    _TypeFilter.all => true,
    _TypeFilter.warnings => event.risk == RiskLevel.warning,
    _TypeFilter.emergencies => event.risk == RiskLevel.emergency,
    _TypeFilter.sos => event.manual,
  };
}

enum _ResponseFilter {
  all('All'),
  unresolved('Open'),
  acknowledged('Acknowledged'),
  resolved('Resolved');

  const _ResponseFilter(this.label);
  final String label;

  bool matches(SafetyEvent event) => switch (this) {
    _ResponseFilter.all => true,
    _ResponseFilter.unresolved => event.response != EventResponse.resolved,
    _ResponseFilter.acknowledged =>
      event.response == EventResponse.acknowledged,
    _ResponseFilter.resolved => event.response == EventResponse.resolved,
  };
}

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  _TypeFilter _type = _TypeFilter.all;
  _ResponseFilter _response = _ResponseFilter.all;

  Future<void> _clear(AppServices app) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear event history?'),
        content: const Text('This permanently removes the events listed here.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Clear history'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      app.emergency.clear(simulating: app.monitor.simulating);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([app.monitor, app.emergency]),
      builder: (context, _) {
        final events = app.emergency.events(simulating: app.monitor.simulating);
        final filtered = events
            .where((e) => _type.matches(e) && _response.matches(e))
            .toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PageHeading(
              title: 'Event history',
              subtitle: 'Stored on this phone • latest 100 events',
            ),
            VitaCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Event type'),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final filter in _TypeFilter.values)
                        ChoiceChip(
                          label: Text(filter.label),
                          selected: _type == filter,
                          onSelected: (_) => setState(() => _type = filter),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text('Response'),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final filter in _ResponseFilter.values)
                        ChoiceChip(
                          label: Text(filter.label),
                          selected: _response == filter,
                          onSelected: (_) =>
                              setState(() => _response = filter),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            kGap,
            if (filtered.isEmpty)
              VitaCard(
                child: Text(
                  events.isEmpty
                      ? 'No events recorded.'
                      : 'No events match these filters.',
                ),
              ),
            for (final event in filtered) ...[
              NavTile(
                icon: event.manual ? Icons.sos : Icons.warning_amber_rounded,
                color: riskColor(context, event.risk),
                title: event.simulated
                    ? '${event.title} (simulated)'
                    : event.title,
                subtitle:
                    '${event.risk.wire} • ${dateTimeLabel(event.time)}\n'
                    '${event.response.label} • ${event.delivery.label}',
                onTap: () {
                  app.emergency.review(event);
                  openScreen(context, EventDetailScreen(eventId: event.id));
                },
              ),
              kGap,
            ],
            Text(
              'Event history is not a medical record.',
              style: TextStyle(color: context.palette.muted),
            ),
            if (events.isNotEmpty)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _clear(app),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Clear history'),
                ),
              ),
          ],
        );
      },
    );
  }
}
