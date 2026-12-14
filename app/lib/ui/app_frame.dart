import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_scope.dart';
import '../models/safety_event.dart';
import '../theme/app_theme.dart';
import 'navigation.dart';
import 'screens/event_detail_screen.dart';
import 'widgets/alert_card.dart';
import 'widgets/dismiss_dialog.dart';

const double _maxAlertWidth = 430;

/// Keeps the simulation label above every screen and floats the current alert
/// over it, including pushed detail screens. The alert overlaps the page, so
/// nothing moves when it appears.
class AppFrame extends StatefulWidget {
  const AppFrame({
    super.key,
    required this.navigatorKey,
    required this.child,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  State<AppFrame> createState() => _AppFrameState();
}

class _AppFrameState extends State<AppFrame> {
  /// The confirmation dialog is open, so the alert behind it is inactive.
  bool _confirming = false;

  void _view(SafetyEvent event) {
    final navigator = widget.navigatorKey.currentState;
    if (navigator == null) return;
    final emergency = AppScope.of(context).emergency;
    navigator.push(appRoute(EventDetailScreen(eventId: event.id)));
    // Removed only once the details are on their way to the screen.
    emergency.review(event);
  }

  /// Acts on the event the user chose, even if a more urgent one arrives while
  /// the dialog is open. Dismissing only marks it as seen: the record, an
  /// active SOS and monitoring are untouched.
  Future<void> _dismiss(SafetyEvent event) async {
    final dialogContext = widget.navigatorKey.currentState?.overlay?.context;
    if (_confirming || dialogContext == null) return;
    final emergency = AppScope.of(context).emergency;
    setState(() => _confirming = true);
    final confirmed = await confirmDismiss(dialogContext);
    if (!mounted) return;
    setState(() => _confirming = false);
    if (confirmed) emergency.review(event);
  }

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
                  top: simulating,
                  bottom: false,
                  child: AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: simulating
                        ? const _SimulationPill()
                        : const SizedBox(width: double.infinity),
                  ),
                ),
              ),
              Expanded(
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: simulating,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      child!,
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: _AlertLayer(
                          event: event,
                          waiting: queue.length - 1,
                          inactive: _confirming,
                          onView: _view,
                          onDismiss: _dismiss,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// Where the alert floats. It slides in and out; only the current alert takes
/// taps, and the space around it passes them through to the page.
class _AlertLayer extends StatelessWidget {
  const _AlertLayer({
    required this.event,
    required this.waiting,
    required this.inactive,
    required this.onView,
    required this.onDismiss,
  });

  final SafetyEvent? event;
  final int waiting;
  final bool inactive;
  final ValueChanged<SafetyEvent> onView;
  final ValueChanged<SafetyEvent> onDismiss;

  @override
  Widget build(BuildContext context) {
    final current = event;
    return SafeArea(
      bottom: false,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 240),
        reverseDuration: const Duration(milliseconds: 180),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, -0.25),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        ),
        layoutBuilder: (shown, leaving) => Stack(
          alignment: Alignment.topCenter,
          children: [
            for (final old in leaving) IgnorePointer(key: old.key, child: old),
            if (shown != null)
              IgnorePointer(key: shown.key, ignoring: false, child: shown),
          ],
        ),
        child: current == null
            ? const SizedBox(key: ValueKey('no-alert'), width: double.infinity)
            : Center(
                key: ValueKey(current.id),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _maxAlertWidth),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
                    child: IgnorePointer(
                      ignoring: inactive,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 150),
                        opacity: inactive ? 0.35 : 1,
                        child: RepaintBoundary(
                          child: AlertCard(
                            event: current,
                            waiting: waiting,
                            onView: () => onView(current),
                            onDismiss: () => onDismiss(current),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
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
