import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../models/safety_event.dart';
import '../../theme/app_theme.dart';

class SosButton extends StatelessWidget {
  const SosButton({super.key});

  Future<void> _confirm(BuildContext context) async {
    final app = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final configured = app.emergency.notifier.isConfigured;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Trigger Emergency SOS?'),
        content: Text(
          configured
              ? 'This records an SOS and sends your emergency message.'
              : 'Emergency messaging is not set up, so NO ONE will be contacted. '
                    'The SOS is only recorded on this phone. If you need help, '
                    'call your local emergency number now.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: dialogContext.palette.emergencyFill,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Trigger SOS'),
          ),
        ],
      ),
    );
    if (accepted != true) return;
    final event = await app.emergency.triggerSos(
      aquatic: app.monitor.current?.aquatic ?? false,
    );
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          event.delivery == DeliveryStatus.delivered
              ? 'SOS sent. Delivery confirmed.'
              : 'SOS recorded on this phone. No message was delivered.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: () => _confirm(context),
    icon: const Icon(Icons.sos),
    label: const Text('Emergency SOS'),
    style: FilledButton.styleFrom(
      backgroundColor: context.palette.emergencyFill,
      foregroundColor: Colors.white,
      minimumSize: const Size(64, 56),
      textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
    ),
  );
}
