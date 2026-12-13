import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../connection/monitor_controller.dart';
import '../../models/telemetry.dart';
import '../../theme/app_theme.dart';
import '../format.dart';
import '../navigation.dart';
import '../widgets/cards.dart';
import '../widgets/connection_pill.dart';
import '../widgets/gyro_panel.dart';
import '../widgets/sos_button.dart';
import 'activity_detail_screen.dart';
import 'battery_detail_screen.dart';
import 'gyroscope_detail_screen.dart';
import 'vital_detail_screen.dart';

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
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PageHeading(title: 'Your health'),
            Align(
              alignment: Alignment.centerLeft,
              child: ConnectionPill(monitor: monitor),
            ),
            kGap,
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
                  onTap: () =>
                      openScreen(context, const VitalDetailScreen.spo2()),
                ),
                MetricCard(
                  key: const Key('card-activity'),
                  label: 'Activity',
                  value: sample?.activity,
                  unit: 'Reported activity',
                  icon: Icons.directions_walk,
                  color: palette.activity,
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

class _GyroCard extends StatelessWidget {
  const _GyroCard({required this.monitor});

  final MonitorController monitor;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final current = monitor.current?.motion.gyro;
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
          if (current == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'Unavailable',
                style: TextStyle(color: palette.muted, fontSize: 20),
              ),
            )
          else
            GyroPanel(
              samples: monitor.history.recent(
                40,
                within: const Duration(minutes: 5),
              ),
              current: current,
              chartHeight: 130,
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
            ? 'Unavailable'
            : sample.aquatic
            ? 'Aquatic (set by the device)'
            : 'Land (set by the device)',
      ),
    );
  }
}

/// Overall state. It does not link to the AI tab.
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
    var color = riskColor(context, risk);

    if (emergency.sosActive) {
      title = 'SOS ACTIVE';
      detail = 'Manual SOS recorded. Check History for its delivery status.';
      icon = Icons.sos;
      color = context.palette.danger;
    } else if (!monitor.live) {
      icon = Icons.sensors_off;
      if (monitor.mode == MonitorMode.idle) {
        title = 'DEVICE DISCONNECTED';
        detail = 'No live readings. Connect a wearable in Settings.';
      } else if (monitor.phase == ConnectionPhase.connecting) {
        title = 'CONNECTING';
        detail = 'Waiting for the first sample.';
      } else {
        title = 'NO DATA';
        detail = monitor.error ?? 'Waiting for data.';
      }
    } else if (risk == RiskLevel.unknown) {
      title = 'RISK UNAVAILABLE';
      detail = 'Receiving telemetry. No risk classification reported.';
      icon = Icons.info_outline;
    } else {
      title = risk == RiskLevel.low ? 'LOW RISK' : risk.wire;
      detail = monitor.simulating
          ? 'Simulated classification'
          : 'Reported by the device. Not a diagnosis.';
      icon = risk == RiskLevel.low
          ? Icons.verified_user_outlined
          : Icons.warning_amber_rounded;
    }

    return VitaCard(
      child: Row(
        children: [
          Icon(icon, color: color, size: 34),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: color,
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
