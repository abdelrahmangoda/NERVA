import 'package:flutter/material.dart';

import '../../models/safety_event.dart';
import '../../models/telemetry.dart';
import '../../theme/alert_colors.dart';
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

/// Below this width the buttons use the whole card instead of lining up with
/// the text.
const double _indentFrom = 300;
const double _iconSize = 40;
const double _iconGap = 12;

/// The floating notification. It has no timer and cannot be swiped away: it
/// stays until the user presses View or confirms Dismiss.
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
    final colors = AlertColors.of(context);
    final severity = Severity.of(event.risk);
    final (accent, onAccent, label) = switch (severity) {
      Severity.critical => (colors.critical, colors.onSeverity, severity.label),
      Severity.warning => (colors.warning, colors.onSeverity, severity.label),
      _ => (colors.brand, colors.onBrand, Severity.info.label),
    };
    final icon = event.manual
        ? Icons.sos
        : severity == Severity.critical || severity == Severity.warning
        ? severity.icon
        : Severity.info.icon;
    final now = DateTime.now();
    final time = event.time;
    final today =
        time.year == now.year &&
        time.month == now.month &&
        time.day == now.day;
    final small = TextStyle(color: colors.muted, fontSize: 11, height: 1.2);

    final body = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: _iconSize,
          height: _iconSize,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, color: accent, size: 22),
        ),
        const SizedBox(width: _iconGap),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Text(
                          label,
                          style: TextStyle(
                            color: accent,
                            fontSize: 10.5,
                            height: 1.2,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                        if (waiting > 0) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              '+$waiting more ${waiting == 1 ? 'alert' : 'alerts'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: small,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    today
                        ? hourLabel(time)
                        : '${shortDate(time)}, ${hourLabel(time)}',
                    style: small,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                event.title,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.text,
                  fontSize: 15,
                  height: 1.25,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                alertSummary(event),
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.muted,
                  fontSize: 12.5,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final actions = Row(
      children: [
        Expanded(
          child: OutlinedButton(
            key: const Key('alert-dismiss'),
            onPressed: onDismiss,
            style: alertSecondaryStyle(colors),
            child: const Text('Dismiss'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FilledButton(
            key: const Key('alert-view'),
            onPressed: onView,
            style: alertPrimaryStyle(accent, onAccent),
            child: const Text('View'),
          ),
        ),
      ],
    );

    final radius = BorderRadius.circular(20);
    // No tooltips here: this sits above the navigator, which owns the overlay.
    return Semantics(
      container: true,
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: colors.shadow,
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          key: const Key('event-banner'),
          color: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: colors.border),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 13, 14, 8),
            child: LayoutBuilder(
              builder: (context, constraints) => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  body,
                  const SizedBox(height: 5),
                  Padding(
                    padding: EdgeInsets.only(
                      left: constraints.maxWidth >= _indentFrom
                          ? _iconSize + _iconGap
                          : 0,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 260),
                        child: actions,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const TextStyle _buttonText = TextStyle(
  fontFamily: kFontFamily,
  fontSize: 13,
  fontWeight: FontWeight.w700,
);

final RoundedRectangleBorder _buttonShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.circular(12),
);

/// Dismiss and Cancel: quiet, outlined.
ButtonStyle alertSecondaryStyle(AlertColors colors) => OutlinedButton.styleFrom(
  foregroundColor: colors.text,
  backgroundColor: colors.secondary,
  side: BorderSide(color: colors.border),
  shape: _buttonShape,
  textStyle: _buttonText,
  minimumSize: const Size(88, 36),
  padding: const EdgeInsets.symmetric(horizontal: 10),
  tapTargetSize: MaterialTapTargetSize.padded,
);

ButtonStyle alertPrimaryStyle(Color fill, Color onFill) =>
    FilledButton.styleFrom(
      foregroundColor: onFill,
      backgroundColor: fill,
      shape: _buttonShape,
      textStyle: _buttonText,
      minimumSize: const Size(88, 36),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      tapTargetSize: MaterialTapTargetSize.padded,
    );
