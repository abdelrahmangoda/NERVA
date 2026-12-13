import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../models/safety_event.dart';
import '../../theme/app_theme.dart';

/// Solid emergency red with a darker pressed colour and no glow or tint.
ButtonStyle emergencyButtonStyle(VitaPalette palette) =>
    FilledButton.styleFrom(
      foregroundColor: palette.onEmergency,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
    ).copyWith(
      backgroundColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.pressed) ||
                states.contains(WidgetState.focused)
            ? palette.emergencyPressed
            : palette.emergencyFill,
      ),
      overlayColor: WidgetStatePropertyAll(
        palette.emergencyPressed.withValues(alpha: 0.35),
      ),
    );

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
            style: emergencyButtonStyle(dialogContext.palette),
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
    style: emergencyButtonStyle(context.palette).copyWith(
      minimumSize: const WidgetStatePropertyAll(Size(64, 60)),
      iconSize: const WidgetStatePropertyAll(28),
      textStyle: const WidgetStatePropertyAll(
        TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 17,
          letterSpacing: 0.3,
        ),
      ),
    ),
  );
}
