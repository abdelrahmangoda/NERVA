import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/safety_event.dart';
import '../../settings/settings_controller.dart';
import '../../theme/app_theme.dart';
import '../format.dart';
import '../widgets/cards.dart';
import '../widgets/detail_scaffold.dart';

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  final TextEditingController _recipient = TextEditingController();

  @override
  void dispose() {
    _recipient.dispose();
    super.dispose();
  }

  String _message(SafetyEvent? event) {
    final name = _recipient.text.trim();
    final mode = event == null
        ? '<mode>'
        : event.aquatic
        ? 'Aquatic'
        : 'Land';
    return 'VitaSense safety alert\n'
        'To: ${name.isEmpty ? '<recipient>' : name}\n'
        'Event: ${event?.title ?? '<event>'}\n'
        'Risk: ${event?.risk.wire ?? '<risk level>'}\n'
        'Mode: $mode\n'
        'Time: ${event == null ? '<time>' : dateTimeLabel(event.time)}'
        '${event?.simulated == true ? '\nSIMULATED EVENT' : ''}';
  }

  Future<void> _copy(String text) async {
    final messenger = ScaffoldMessenger.of(context);
    var copied = true;
    try {
      await Clipboard.setData(ClipboardData(text: text));
    } catch (_) {
      copied = false;
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          copied
              ? 'Message copied. It has not been sent.'
              : 'Could not copy. Select the text instead.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Emergency notifications',
    builder: (context, app) {
      final palette = context.palette;
      final settings = app.settings;
      final events = app.emergency.events(simulating: app.monitor.simulating);
      final latest = events.isEmpty ? null : events.first;
      final message = _message(latest);
      return [
        VitaCard(
          tinted: true,
          child: InfoRow(
            icon: Icons.info_outline,
            color: palette.warning,
            label: 'Status',
            value: app.emergency.notifier.isConfigured
                ? 'Messaging service connected'
                : 'Not connected. No messages are sent to anyone.',
          ),
        ),
        kGap,
        VitaCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Preferred channel'),
              DropdownButton<String>(
                isExpanded: true,
                value: settings.channel,
                items: [
                  for (final channel in kNotificationChannels)
                    DropdownMenuItem(value: channel, child: Text(channel)),
                ],
                onChanged: (value) {
                  if (value != null) settings.setChannel(value);
                },
              ),
              kGap,
              TextField(
                controller: _recipient,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Recipient name',
                  helperText: 'Used in the preview only. Not saved.',
                  border: OutlineInputBorder(),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Show message preview'),
                value: settings.messagePreview,
                onChanged: settings.setMessagePreview,
              ),
            ],
          ),
        ),
        if (settings.messagePreview) ...[
          kGap,
          VitaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${settings.channel} message preview',
                  style: TextStyle(
                    color: palette.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                kGap,
                SelectableText(message),
                kGap,
                OutlinedButton.icon(
                  onPressed: () => _copy(message),
                  icon: const Icon(Icons.copy),
                  label: const Text('Copy message'),
                ),
              ],
            ),
          ),
        ],
      ];
    },
  );
}
