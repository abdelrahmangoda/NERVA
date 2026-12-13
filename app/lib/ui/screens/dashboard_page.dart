import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../connection/monitor_controller.dart';
import '../../history/bucket.dart';
import '../../history/history_repository.dart';
import '../../models/telemetry.dart';
import '../../theme/app_theme.dart';
import '../format.dart';
import '../navigation.dart';
import '../widgets/cards.dart';
import '../widgets/gyro_panel.dart';
import '../widgets/severity.dart';
import '../widgets/sos_button.dart';
import '../widgets/sparkline.dart';
import 'activity_detail_screen.dart';
import 'battery_detail_screen.dart';
import 'gyroscope_detail_screen.dart';
import 'vital_detail_screen.dart';

/// Health overview. Connection status and controls live only in Settings.
class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([app.monitor, app.emergency]),
      builder: (context, _) {
        final palette = context.palette;
        final monitor = app.monitor;
        final sample = monitor.current;
        final history = monitor.history;
        final now = DateTime.now();
        final end = now.add(const Duration(seconds: 1));
        final recent = history.samplesBetween(
          now.subtract(const Duration(minutes: 10)),
          end,
        );
        final batteryTrend = history.buckets(
          Resolution.minute,
          now.subtract(const Duration(hours: 1)),
          end,
        );
        final today = history.segments(
          DateTime(now.year, now.month, now.day),
          end,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeading(
              title: 'Your health',
              subtitle: '${weekdayLabel(now)} ${shortDate(now)}',
            ),
            SafetyStatusCard(app: app),
            kGap,
            ResponsiveGrid(
              children: [
                MetricCard(
                  key: const Key('card-heart-rate'),
                  label: 'Heart rate',
                  value: sample?.heartRate?.toString(),
                  unit: 'BPM',
                  icon: Icons.favorite_border,
                  color: palette.heartRate,
                  trend: Sparkline(
                    values: [for (final s in recent) s.heartRate?.toDouble()],
                    color: palette.heartRate,
                  ),
                  onTap: () => openScreen(
                    context,
                    const VitalDetailScreen.heartRate(),
                  ),
                ),
                MetricCard(
                  key: const Key('card-spo2'),
                  label: 'Blood oxygen',
                  value: sample?.spo2?.toString(),
                  unit: 'SpO₂ %',
                  icon: Icons.air,
                  color: palette.spo2,
                  trend: Sparkline(
                    values: [for (final s in recent) s.spo2?.toDouble()],
                    color: palette.spo2,
                  ),
                  onTap: () =>
                      openScreen(context, const VitalDetailScreen.spo2()),
                ),
                MetricCard(
                  key: const Key('card-activity'),
                  label: 'Activity',
                  value: sample?.activity,
                  unit: "Today's mix",
                  icon: Icons.directions_walk,
                  color: palette.activity,
                  trend: _ActivityBar(segments: today),
                  onTap: () =>
                      openScreen(context, const ActivityDetailScreen()),
                ),
                MetricCard(
                  key: const Key('card-battery'),
                  label: 'Battery',
                  value: sample?.battery?.toString(),
                  unit: '%',
                  icon: Icons.battery_std,
                  color: palette.battery,
                  trend: Sparkline(
                    values: [
                      for (final bucket in batteryTrend)
                        bucket[Metric.battery]?.average,
                    ],
                    color: palette.battery,
                  ),
                  onTap: () =>
                      openScreen(context, const BatteryDetailScreen()),
                ),
              ],
            ),
            kGap,
            _GyroCard(monitor: monitor),
            kGap,
            VitaCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: AquaticModeTile(monitor: monitor),
            ),
            const SizedBox(height: 16),
            const SosButton(),
          ],
        );
      },
    );
  }
}

/// Today's activities as proportions of the recorded time.
class _ActivityBar extends StatelessWidget {
  const _ActivityBar({required this.segments});

  final List<ActivitySegment> segments;

  @override
  Widget build(BuildContext context) {
    final totals = <String, int>{};
    for (final segment in segments) {
      final seconds = segment.duration.inSeconds;
      if (seconds > 0) {
        totals[segment.activity] = (totals[segment.activity] ?? 0) + seconds;
      }
    }
    return SizedBox(
      height: 28,
      child: Center(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            height: 8,
            child: totals.isEmpty
                ? ColoredBox(
                    color: context.palette.border,
                    child: const SizedBox.expand(),
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final entry in totals.entries)
                        Expanded(
                          flex: entry.value,
                          child: ColoredBox(
                            color: activityColor(context, entry.key),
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

class _GyroCard extends StatelessWidget {
  const _GyroCard({required this.monitor});

  final MonitorController monitor;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return VitaCard(
      key: const Key('card-gyroscope'),
      onTap: () => openScreen(context, const GyroscopeDetailScreen()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.rotate_right, color: palette.gyro),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Gyroscope',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Icon(Icons.chevron_right, color: palette.muted, size: 20),
            ],
          ),
          const SizedBox(height: 10),
          GyroPanel(
            samples: monitor.history.recent(
              40,
              since: DateTime.now().subtract(const Duration(minutes: 5)),
            ),
            current: monitor.current?.motion.gyro,
            chartHeight: 110,
            window: 40,
          ),
        ],
      ),
    );
  }
}

/// Land or aquatic mode. Only simulation lets the user change it, because the
/// telemetry contract is read-only.
class AquaticModeTile extends StatelessWidget {
  const AquaticModeTile({super.key, required this.monitor});

  final MonitorController monitor;

  @override
  Widget build(BuildContext context) {
    final sample = monitor.current;
    if (monitor.simulating) {
      return SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Aquatic mode'),
        subtitle: const Text('Changes the simulated scenario'),
        value: monitor.aquaticSimulation,
        onChanged: monitor.setAquaticSimulation,
      );
    }
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        sample?.aquatic == true ? Icons.pool : Icons.landscape_outlined,
        color: context.palette.spo2,
      ),
      title: const Text('Monitoring mode'),
      subtitle: Text(
        sample == null
            ? '—'
            : sample.aquatic
            ? 'Aquatic'
            : 'Land',
      ),
    );
  }
}

/// Health and safety overview. It does not link to the AI tab.
class SafetyStatusCard extends StatelessWidget {
  const SafetyStatusCard({super.key, required this.app});

  final AppServices app;

  @override
  Widget build(BuildContext context) {
    final monitor = app.monitor;
    final emergency = app.emergency;
    final risk = monitor.prediction?.risk ?? RiskLevel.unknown;
    final String title;
    final String detail;
    final IconData icon;
    var severity = Severity.of(risk);

    if (emergency.sosActive) {
      title = 'SOS active';
      detail = 'Manual SOS recorded. Check History for its delivery status.';
      icon = Icons.sos;
      severity = Severity.critical;
    } else if (!monitor.live) {
      title = 'Safety status';
      detail = '—';
      icon = Icons.shield_outlined;
      severity = Severity.unknown;
    } else if (risk == RiskLevel.unknown) {
      title = 'Monitoring';
      detail = 'No risk level reported.';
      icon = Icons.shield_outlined;
    } else {
      title = switch (risk) {
        RiskLevel.low => 'Low risk',
        RiskLevel.warning => 'Warning',
        _ => 'Emergency',
      };
      detail = monitor.simulating
          ? 'Simulated classification'
          : 'Reported by the device. Not a diagnosis.';
      icon = severity.icon;
    }

    return VitaCard(
      child: Row(
        children: [
          SeverityIcon(severity, icon: icon, size: 46),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: severity == Severity.unknown
                        ? context.palette.text
                        : severity.color(context.palette),
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
                Text(detail, style: TextStyle(color: context.palette.muted)),
              ],
            ),
          ),
          if (emergency.sosActive)
            TextButton(
              onPressed: emergency.resetSos,
              child: const Text('Reset SOS'),
            ),
        ],
      ),
    );
  }
}
