import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_scope.dart';
import '../theme/app_theme.dart';
import 'navigation.dart';
import 'screens/event_detail_screen.dart';
import 'widgets/alert_card.dart';

const double _maxAlertWidth = 620;

/// Keeps the simulation label and the floating alert above every screen,
/// including pushed detail screens. The page moves down to make room, so an
/// alert that stays open never hides the back button or other controls.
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
        final palette = context.palette;
        final simulating = app.monitor.simulating;
        final queue = app.emergency.queue(simulating: simulating);
        final event = queue.isEmpty ? null : queue.first;
        final hasTop = simulating || event != null;
        // Both children are always present so the navigator keeps its state.
        return ColoredBox(
          color: palette.background,
          child: Column(
            children: [
              AnnotatedRegion<SystemUiOverlayStyle>(
                value: Theme.of(context).brightness == Brightness.dark
                    ? SystemUiOverlayStyle.light
                    : SystemUiOverlayStyle.dark,
                child: SafeArea(
                  top: hasTop,
                  bottom: false,
                  child: AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (simulating) const _SimulationPill(),
                        if (event != null)
                          Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                maxWidth: _maxAlertWidth,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  8,
                                  12,
                                  10,
                                ),
                                child: _Entrance(
                                  // A new alert slides in again.
                                  key: ValueKey(event.id),
                                  child: AlertCard(
                                    event: event,
                                    waiting: queue.length - 1,
                                    onView: () {
                                      app.emergency.review(event);
                                      navigatorKey.currentState?.push(
                                        vitaRoute(
                                          EventDetailScreen(eventId: event.id),
                                        ),
                                      );
                                    },
                                    onDismiss: () =>
                                        app.emergency.review(event),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: hasTop,
                  child: child!,
                ),
              ),
            ],
          ),
        );
      },
      child: child,
    );
  }
}

/// Slides and fades its child in once.
class _Entrance extends StatelessWidget {
  const _Entrance({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween<double>(begin: 0, end: 1),
    duration: const Duration(milliseconds: 280),
    curve: Curves.easeOutCubic,
    builder: (context, t, child) => Opacity(
      opacity: t,
      child: Transform.translate(
        offset: Offset(0, -16 * (1 - t)),
        child: child,
      ),
    ),
    child: child,
  );
}

class _SimulationPill extends StatelessWidget {
  const _SimulationPill();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = palette.warning;
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
        child: Material(
          color: palette.card,
          shape: StadiumBorder(
            side: BorderSide(color: color.withValues(alpha: 0.5)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.science_outlined, color: color, size: 15),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'SIMULATED DATA • not from a device',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
