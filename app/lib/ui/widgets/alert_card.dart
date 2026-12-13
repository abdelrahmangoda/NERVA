import 'package:flutter/material.dart';

import '../../models/safety_event.dart';
import '../../models/telemetry.dart';
import '../../theme/app_theme.dart';
import '../format.dart';
import 'severity.dart';

/// What happened, in one line. Never claims delivery that was not confirmed.
String alertSummary(SafetyEvent event) {
  final heartRate = event.heartRate;
  final spo2 = event.spo2;
  return [
    if (event.simulated) 'Simulated',
    if (event.manual)
      'Recorded on this phone'
    else if (heartRate == null && spo2 == null)
      'Reported by the device'
    else ...[
      if (heartRate != null) 'Heart rate $heartRate BPM',
      if (spo2 != null) 'SpO₂ $spo2%',
    ],
    if (event.risk == RiskLevel.emergency && !event.simulated)
      event.delivery.label,
  ].join(' • ');
}

/// The floating in-app notification. It has no timer: it stays until the user
/// presses View or Dismiss.
class AlertCard extends StatelessWidget {
  const AlertCard({
    super.key,
    required this.event,
    required this.waiting,
    required this.onView,
    required this.onDismiss,
  });

  final SafetyEvent event;

  /// Other alerts queued behind this one.
  final int waiting;
  final VoidCallback onView;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final severity = Severity.of(event.risk);
    final color = severity.color(palette);
    final radius = BorderRadius.circular(kCardRadius);
    final now = DateTime.now();
    final time = event.time;
    final today =
        time.year == now.year &&
        time.month == now.month &&
        time.day == now.day;

    final details = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SeverityBadge(severity),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                event.manual
                    ? 'SOS'
                    : event.aquatic
                    ? 'Aquatic'
                    : 'Risk alert',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: palette.muted, fontSize: 12),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              today ? hourLabel(time) : '${shortDate(time)}, ${hourLabel(time)}',
              style: TextStyle(color: palette.muted, fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          event.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: palette.text,
            fontSize: 16,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.2,
          ),
        ),
        Text(
          alertSummary(event),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: palette.muted, fontSize: 13),
        ),
      ],
    );

    final body = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SeverityIcon(severity, icon: event.manual ? Icons.sos : null),
        const SizedBox(width: 12),
        Expanded(child: details),
      ],
    );

    const buttonSize = Size(80, 40);
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        OutlinedButton(
          key: const Key('alert-dismiss'),
          onPressed: onDismiss,
          style: OutlinedButton.styleFrom(
            foregroundColor: palette.text,
            minimumSize: buttonSize,
            tapTargetSize: MaterialTapTargetSize.padded,
          ),
          child: const Text('Dismiss'),
        ),
        const SizedBox(width: 8),
        FilledButton(
          key: const Key('alert-view'),
          onPressed: onView,
          style: FilledButton.styleFrom(
            backgroundColor: color,
            foregroundColor: palette.onSeverity,
            minimumSize: buttonSize,
            tapTargetSize: MaterialTapTargetSize.padded,
          ),
          child: const Text('View'),
        ),
      ],
    );

    final more = waiting == 0
        ? const SizedBox.shrink()
        : Text(
            '+$waiting more ${waiting == 1 ? 'alert' : 'alerts'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.text,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          );

    // No tooltips here: this sits above the navigator, which owns the overlay.
    return Semantics(
      container: true,
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: palette.shadow,
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          key: const Key('event-banner'),
          color: palette.floating,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(
              color: color.withValues(alpha: 0.6),
              width: 1.2,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth >= 500) {
                  return Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            body,
                            Padding(
                              padding: const EdgeInsets.only(left: 52),
                              child: more,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      actions,
                    ],
                  );
                }
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    body,
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(child: more),
                        actions,
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
