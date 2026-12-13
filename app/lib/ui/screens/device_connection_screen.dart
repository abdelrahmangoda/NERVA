import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../connection/monitor_controller.dart';
import '../../models/telemetry.dart';
import '../../theme/app_theme.dart';
import '../format.dart';
import '../widgets/cards.dart';
import '../widgets/connection_pill.dart';
import '../widgets/detail_scaffold.dart';

/// The only place where the wearable connection is configured.
class DeviceConnectionScreen extends StatefulWidget {
  const DeviceConnectionScreen({super.key});

  @override
  State<DeviceConnectionScreen> createState() => _DeviceConnectionScreenState();
}

class _DeviceConnectionScreenState extends State<DeviceConnectionScreen> {
  TextEditingController? _address;
  String? _inputError;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _address ??= TextEditingController(
      text: AppScope.of(context).monitor.endpoint,
    );
  }

  @override
  void dispose() {
    _address?.dispose();
    super.dispose();
  }

  void _connect(MonitorController monitor) {
    final error = monitor.connect(_address!.text);
    setState(() => _inputError = error);
    if (error == null) {
      _address!.text = monitor.endpoint;
      FocusManager.instance.primaryFocus?.unfocus();
    }
  }

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Device Connection',
    builder: (context, app) {
      final palette = context.palette;
      final monitor = app.monitor;
      final sample = monitor.current;
      final lastUpdate = monitor.lastDeviceUpdate;
      final fields = [
        ('Heart rate', sample?.heartRate != null),
        ('SpO₂', sample?.spo2 != null),
        ('Gyroscope', sample?.motion.gyro != null),
        ('Battery', sample?.battery != null),
        ('Depth', sample?.depth != null),
        ('Submersion', sample?.submersion != null),
        ('Activity', sample?.activity != null),
        ('Risk level', (sample?.risk ?? RiskLevel.unknown) != RiskLevel.unknown),
        ('Model confidence', sample?.modelConfidence != null),
      ];
      return [
        VitaCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('endpoint-field'),
                controller: _address,
                keyboardType: TextInputType.url,
                autocorrect: false,
                onSubmitted: (_) => _connect(monitor),
                onChanged: (_) {
                  if (_inputError != null) setState(() => _inputError = null);
                },
                decoration: InputDecoration(
                  labelText: 'ESP32 IP address or endpoint',
                  hintText: kDefaultEndpoint,
                  errorText: _inputError,
                  errorMaxLines: 3,
                  border: const OutlineInputBorder(),
                ),
              ),
              kGap,
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  FilledButton.icon(
                    onPressed: () => _connect(monitor),
                    icon: const Icon(Icons.link),
                    label: const Text('Connect'),
                  ),
                  OutlinedButton.icon(
                    onPressed: monitor.deviceSelected
                        ? monitor.disconnect
                        : null,
                    icon: const Icon(Icons.link_off),
                    label: const Text('Disconnect'),
                  ),
                ],
              ),
              if (monitor.simulating) ...[
                kGap,
                Text(
                  'Simulation is on. Connecting a device turns it off.',
                  style: TextStyle(color: palette.warning),
                ),
              ],
            ],
          ),
        ),
        kGap,
        VitaCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: ConnectionPill(monitor: monitor),
              ),
              if (monitor.error != null) ...[
                kGap,
                Text(monitor.error!, style: TextStyle(color: palette.danger)),
                Text(
                  'Retrying automatically (failed attempts: ${monitor.failures}).',
                  style: TextStyle(color: palette.muted),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: monitor.pollNow,
                    child: const Text('Retry now'),
                  ),
                ),
              ],
              InfoRow(
                icon: Icons.update,
                label: 'Last successful data update',
                value: lastUpdate == null
                    ? 'Never'
                    : dateTimeLabel(lastUpdate),
              ),
              InfoRow(
                icon: Icons.bookmark_outline,
                label: 'Saved device address',
                value: monitor.endpoint,
              ),
              InfoRow(
                icon: Icons.badge_outlined,
                label: 'Device ID',
                value: sample?.deviceId ?? 'Unavailable',
              ),
              const SizedBox(height: 8),
              const Text('Update interval'),
              const SizedBox(height: 6),
              SegmentedButton<int>(
                segments: [
                  for (final seconds in kPollSeconds)
                    ButtonSegment(value: seconds, label: Text('$seconds s')),
                ],
                selected: {monitor.pollInterval.inSeconds},
                onSelectionChanged: (selection) => monitor.setPollInterval(
                  Duration(seconds: selection.first),
                ),
              ),
            ],
          ),
        ),
        const SectionTitle('Telemetry availability'),
        VitaCard(
          child: Column(
            children: [
              for (final (label, present) in fields)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Icon(
                        present
                            ? Icons.check_circle
                            : Icons.remove_circle_outline,
                        size: 18,
                        color: present ? palette.success : palette.muted,
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(label)),
                      Text(
                        present ? 'Available' : 'Unavailable',
                        style: TextStyle(color: palette.muted),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        kGap,
        Text(
          'Phone and ESP32 must be on the same trusted Wi-Fi. Local HTTP is '
          'not encrypted.',
          style: TextStyle(color: palette.muted),
        ),
      ];
    },
  );
}
