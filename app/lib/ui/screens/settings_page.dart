import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../history/history_repository.dart';
import '../../theme/app_theme.dart';
import '../navigation.dart';
import '../widgets/cards.dart';
import 'device_connection_screen.dart';
import 'notification_settings_screen.dart';
import 'previews_screens.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  /// Shortening the period deletes older data, so it is confirmed first.
  Future<void> _setRetention(
    BuildContext context,
    AppServices app,
    int days,
  ) async {
    if (days < app.settings.retentionDays) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Keep less history?'),
          content: Text(
            'Recorded data older than $days days will be permanently deleted.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Delete older data'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    app.settings.setRetentionDays(days);
  }

  Future<void> _clearReadings(BuildContext context, AppServices app) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear stored readings?'),
        content: const Text(
          'This permanently removes the reading history on this phone. Event '
          'history is kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Clear readings'),
          ),
        ],
      ),
    );
    if (confirmed == true) await app.monitor.clearHistory();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([app.monitor, app.settings]),
      builder: (context, _) {
        final palette = context.palette;
        final settings = app.settings;
        final monitor = app.monitor;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PageHeading(title: 'Settings'),
            NavTile(
              key: const Key('open-device-connection'),
              icon: Icons.watch_outlined,
              title: 'Device Connection',
              subtitle: 'Connect and manage your wearable',
              onTap: () => openScreen(context, const DeviceConnectionScreen()),
            ),
            kGap,
            VitaCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: Icon(
                  settings.night
                      ? Icons.dark_mode_outlined
                      : Icons.light_mode_outlined,
                  color: palette.accent,
                ),
                title: const Text('Night mode'),
                value: settings.night,
                onChanged: settings.setNight,
              ),
            ),
            kGap,
            NavTile(
              icon: Icons.send_outlined,
              title: 'Emergency notifications',
              subtitle: '${settings.channel} • not connected',
              onTap: () =>
                  openScreen(context, const NotificationSettingsScreen()),
            ),
            const SectionTitle('Testing'),
            VitaCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: SwitchListTile(
                key: const Key('simulation-switch'),
                contentPadding: EdgeInsets.zero,
                secondary: Icon(Icons.science_outlined, color: palette.warning),
                title: const Text('Simulation mode'),
                subtitle: const Text(
                  'Generated test data, clearly labelled. Disconnects the '
                  'device and turns off when the app restarts.',
                ),
                value: monitor.simulating,
                onChanged: monitor.setSimulation,
              ),
            ),
            const SectionTitle('Data and integrations'),
            VitaCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Keep history for',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final days in kRetentionChoices)
                        ChoiceChip(
                          key: Key('retention-$days'),
                          label: Text(switch (days) {
                            365 => '1 year',
                            730 => '2 years',
                            _ => '$days days',
                          }),
                          selected: settings.retentionDays == days,
                          onSelected: (_) => _setRetention(context, app, days),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Daily summaries and activity are kept this long. Hourly '
                    'detail is kept up to 90 days, minute detail 7 days and '
                    'every reading 6 hours.',
                    style: TextStyle(color: palette.muted, fontSize: 12),
                  ),
                  if (monitor.history.storageFailed && !monitor.simulating) ...[
                    const SizedBox(height: 8),
                    Text(
                      'History cannot be saved on this device. It will be lost '
                      'when the app closes.',
                      style: TextStyle(color: palette.danger),
                    ),
                  ],
                ],
              ),
            ),
            kGap,
            NavTile(
              icon: Icons.delete_outline,
              title: 'Clear stored readings',
              subtitle: 'Heart rate, SpO₂, motion, activity and battery history',
              onTap: () => _clearReadings(context, app),
            ),
            kGap,
            const VitaCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  InfoRow(
                    icon: Icons.cloud_outlined,
                    label: 'Firebase',
                    value: 'Not connected',
                  ),
                  InfoRow(
                    icon: Icons.memory,
                    label: 'TinyML model',
                    value: 'Runs on the wearable when integrated',
                  ),
                  InfoRow(
                    icon: Icons.nfc,
                    label: 'NFC pairing',
                    value: 'Not implemented',
                  ),
                ],
              ),
            ),
            const SectionTitle('Role previews'),
            NavTile(
              icon: Icons.pool,
              title: 'Lifeguard view',
              subtitle: 'Open events on this phone',
              onTap: () => openScreen(context, const LifeguardPreviewScreen()),
            ),
            kGap,
            NavTile(
              icon: Icons.admin_panel_settings_outlined,
              title: 'Admin view',
              subtitle: 'Integration status',
              onTap: () => openScreen(context, const AdminPreviewScreen()),
            ),
          ],
        );
      },
    );
  }
}
