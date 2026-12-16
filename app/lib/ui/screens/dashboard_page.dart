import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../health/status.dart';
import '../../models/telemetry.dart';
import '../../theme/app_theme.dart';
import '../dashboard/alerts_card.dart';
import '../dashboard/dash_card.dart';
import '../dashboard/gyro_card.dart';
import '../dashboard/health_card.dart';
import '../dashboard/info_cards.dart';
import '../dashboard/vital_trends.dart';
import '../format.dart';
import '../icons/app_icon.dart';
import '../navigation.dart';
import '../widgets/severity.dart';
import '../widgets/sos_button.dart';
import 'activity_detail_screen.dart';
import 'event_detail_screen.dart';
import 'fall_detail_screen.dart';
import 'gyroscope_detail_screen.dart';
import 'vital_detail_screen.dart';

/// The approved dashboard: status, vitals, activity and falls, trends,
/// gyroscope and recent alerts. Every value comes from recorded data.
class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key, required this.onOpenHistory});

  final VoidCallback onOpenHistory;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        app.monitor,
        app.emergency,
        app.settings,
      ]),
      builder: (context, _) {
        final monitor = app.monitor;
        final settings = app.settings;
        final sample = monitor.current;
        final history = monitor.history;
        final now = DateTime.now();
        final lastMinute = history.samplesBetween(
          now.subtract(const Duration(minutes: 1)),
          now.add(const Duration(seconds: 1)),
        );

        final status = healthStatus(
          sosActive: app.emergency.sosActive,
          sample: sample,
          risk: monitor.prediction?.risk ?? RiskLevel.unknown,
          heartRateLow: settings.heartRateLow,
          heartRateHigh: settings.heartRateHigh,
          spo2Low: settings.spo2Low,
        );

        final segment = history.latestSegment;
        final activity = sample?.activity;
        final since = activity != null && segment?.activity == activity
            ? 'Since ${clock12(segment!.start)}'
            : 'No live data';
        final fall = fallState(sample);

        return Padding(
          padding: const EdgeInsets.fromLTRB(9, 2, 9, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HealthCard(
                key: const Key('card-health'),
                status: status,
                action: app.emergency.sosActive
                    ? TextButton(
                        onPressed: app.emergency.resetSos,
                        style: TextButton.styleFrom(
                          foregroundColor: context.palette.onEmergency,
                          padding: EdgeInsets.zero,
                        ),
                        child: const Text('Reset SOS'),
                      )
                    : null,
              ),
              const SizedBox(height: kDashGap),
              DashCard(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    Icon(
                      monitor.aquaticMode ? Icons.pool : Icons.directions_walk,
                      size: 20,
                      color: monitor.aquaticMode
                          ? const Color(0xFF38BDF8)
                          : context.palette.accent,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            monitor.aquaticMode ? 'Aquatic Mode' : 'Normal Mode',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: context.palette.text,
                            ),
                          ),
                          Text(
                            monitor.aquaticMode
                                ? 'Swimming AI & water safety active'
                                : 'Land activity & fall detection active',
                            style: TextStyle(
                              fontSize: 10,
                              color: context.palette.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      key: const Key('switch-aquatic-mode'),
                      value: monitor.aquaticMode,
                      onChanged: monitor.setAquaticMode,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: kDashGap),
              _Pair(
                VitalCard(
                  key: const Key('card-heart-rate'),
                  glyph: AppGlyph.heartSolid,
                  title: 'Heart Rate',
                  value: sample?.heartRate,
                  unit: 'bpm',
                  placeholderText:
                      sample?.vitalsReading == true ? 'Reading...' : null,
                  label: vitalLabel(
                    value: sample?.heartRate,
                    recent: [for (final s in lastMinute) ?s.heartRate],
                    spread: 10,
                    low: settings.heartRateLow,
                    high: settings.heartRateHigh,
                    readingInProgress: sample?.vitalsReading == true,
                  ),
                  onTap: () => openScreen(
                    context,
                    const VitalDetailScreen.heartRate(),
                  ),
                ),
                VitalCard(
                  key: const Key('card-spo2'),
                  glyph: AppGlyph.lungs,
                  title: 'SpO₂',
                  value: sample?.spo2,
                  unit: '%',
                  placeholderText:
                      sample?.vitalsReading == true ? 'Reading...' : null,
                  label: vitalLabel(
                    value: sample?.spo2,
                    recent: [for (final s in lastMinute) ?s.spo2],
                    spread: 3,
                    low: settings.spo2Low,
                    isSpo2: true,
                    readingInProgress: sample?.vitalsReading == true,
                  ),
                  onTap: () =>
                      openScreen(context, const VitalDetailScreen.spo2()),
                ),
              ),
              const SizedBox(height: kDashGap),
              _Pair(
                VitalCard(
                  key: const Key('card-temperature'),
                  iconData: Icons.thermostat,
                  title: 'Temperature',
                  value: sample?.temperature,
                  unit: '°C',
                  label: temperatureLabel(sample?.temperature),
                  onTap: () => openScreen(
                    context,
                    const VitalDetailScreen.temperature(),
                  ),
                ),
                VitalCard(
                  key: const Key('card-humidity'),
                  iconData: Icons.water_drop,
                  title: 'Humidity',
                  value: sample?.humidity,
                  unit: '%',
                  label: humidityLabel(sample?.humidity),
                  onTap: () => openScreen(
                    context,
                    const VitalDetailScreen.humidity(),
                  ),
                ),
              ),
              const SizedBox(height: kDashGap),
              _Pair(
                StateCard(
                  key: const Key('card-activity'),
                  glyph: AppGlyph.running,
                  title: 'Activity',
                  value: activity ?? 'Unavailable',
                  detail: since,
                  muted: activity == null,
                  onTap: () =>
                      openScreen(context, const ActivityDetailScreen()),
                ),
                StateCard(
                  key: const Key('card-fall'),
                  glyph: switch (fall) {
                    FallState.none => AppGlyph.shieldCheck,
                    FallState.unavailable => AppGlyph.shield,
                    _ => AppGlyph.shieldAlert,
                  },
                  title: 'Fall Detection',
                  value: fall.label,
                  detail: switch (fall) {
                    FallState.none => 'Active',
                    FallState.detected => 'Reported now',
                    FallState.possible => 'From activity label',
                    FallState.unavailable => 'No fall data',
                  },
                  alert: fall == FallState.detected ||
                      fall == FallState.possible,
                  muted: fall == FallState.unavailable,
                  onTap: () => openScreen(context, const FallDetailScreen()),
                ),
              ),
              const SizedBox(height: kDashGap),
              VitalTrends(history: history),
              const SizedBox(height: kDashGap),
              _Pair(
                GyroCard(
                  key: const Key('card-gyroscope'),
                  current: sample?.motion.gyro,
                  motion: sample?.motion,
                  samples: lastMinute,
                  onTap: () =>
                      openScreen(context, const GyroscopeDetailScreen()),
                ),
                AlertsCard(
                  key: const Key('card-alerts'),
                  lines: _alertLines(context, app, now),
                  onTap: onOpenHistory,
                ),
              ),
              const SizedBox(height: 14),
              const SosButton(),
            ],
          ),
        );
      },
    );
  }

  /// The newest events and the latest change of activity.
  List<AlertLine> _alertLines(
    BuildContext context,
    AppServices app,
    DateTime now,
  ) {
    final palette = context.palette;
    String when(DateTime time) =>
        time.year == now.year &&
            time.month == now.month &&
            time.day == now.day
        ? clock12(time)
        : shortDate(time);

    final lines = <(DateTime, AlertLine)>[
      for (final event in app.emergency
          .events(simulating: app.monitor.simulating)
          .take(2))
        (
          event.time,
          AlertLine(
            title: event.title,
            time: when(event.time),
            glyph: event.risk == RiskLevel.emergency
                ? AppGlyph.alertCircle
                : AppGlyph.alertTriangle,
            color: Severity.of(event.risk).color(palette),
            onTap: () {
              app.emergency.review(event);
              openScreen(context, EventDetailScreen(eventId: event.id));
            },
          ),
        ),
    ];
    final segment = app.monitor.history.latestSegment;
    if (segment != null) {
      lines.add((
        segment.start,
        AlertLine(
          title: 'Activity: ${segment.activity}',
          time: when(segment.start),
          glyph: AppGlyph.checkCircle,
          onTap: () => openScreen(context, const ActivityDetailScreen()),
        ),
      ));
    }
    lines.sort((a, b) => b.$1.compareTo(a.$1));
    return [for (final (_, line) in lines) line];
  }
}

/// Two cards of equal width and height.
class _Pair extends StatelessWidget {
  const _Pair(this.first, this.second);

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: first),
        const SizedBox(width: kDashGap),
        Expanded(child: second),
      ],
    ),
  );
}
