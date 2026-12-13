import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/safety_event.dart';
import '../theme/app_theme.dart';
import 'format.dart';
import 'navigation.dart';
import 'screens/event_detail_screen.dart';

/// Keeps the simulation label and abnormal-event banner above every screen,
/// including pushed detail screens.
class AppFrame extends StatelessWidget {
  const AppFrame({
    super.key,
    required this.navigatorKey,
    required this.child,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([app.monitor, app.emergency]),
      builder: (context, child) {
        final simulating = app.monitor.simulating;
        final event = app.emergency.pending(simulating: simulating);
        final hasTop = simulating || event != null;
        // Both children are always present so the navigator keeps its state.
        return Column(
          children: [
            hasTop
                ? Material(
                    color: context.palette.card,
                    child: SafeArea(
                      bottom: false,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (simulating) const _SimulationStrip(),
                          if (event != null)
                            _EventBanner(
                              event: event,
                              onView: () {
                                app.emergency.review(event);
                                navigatorKey.currentState?.push(
                                  vitaRoute(
                                    EventDetailScreen(eventId: event.id),
                                  ),
                                );
                              },
                              onDismiss: () => app.emergency.review(event),
                            ),
                        ],
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: hasTop,
                child: child!,
              ),
            ),
          ],
        );
      },
      child: child,
    );
  }
}

class _SimulationStrip extends StatelessWidget {
  const _SimulationStrip();

  @override
  Widget build(BuildContext context) {
    final color = context.palette.warning;
    return Container(
      color: color.withValues(alpha: 0.14),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Text(
        'SIMULATED DATA • not from a device',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _EventBanner extends StatelessWidget {
  const _EventBanner({
    required this.event,
    required this.onView,
    required this.onDismiss,
  });

  final SafetyEvent event;
  final VoidCallback onView;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final color = riskColor(context, event.risk);
    // No tooltips here: this sits above the navigator, which owns the overlay.
    return Container(
      key: const Key('event-banner'),
      color: color.withValues(alpha: 0.12),
      padding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
      child: Row(
        children: [
          Icon(Icons.notifications_active_outlined, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${event.risk.wire} • ${event.title}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: color, fontWeight: FontWeight.w800),
                ),
                Text(
                  clockLabel(event.time),
                  style: TextStyle(
                    color: context.palette.muted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          TextButton(onPressed: onView, child: const Text('View')),
          Semantics(
            label: 'Dismiss notification',
            child: IconButton(
              onPressed: onDismiss,
              icon: const Icon(Icons.close, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}
