import 'package:flutter/material.dart';

import '../../theme/alert_colors.dart';
import 'alert_card.dart';

/// Asks before a floating alert is removed. True only for an explicit
/// Dismiss; Cancel, back and tapping outside all keep the alert.
Future<bool> confirmDismiss(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => const _DismissDialog(),
    ) ??
    false;

class _DismissDialog extends StatelessWidget {
  const _DismissDialog();

  @override
  Widget build(BuildContext context) {
    final colors = AlertColors.of(context);
    final text = Theme.of(context).textTheme;
    return AlertDialog(
      key: const Key('dismiss-dialog'),
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: colors.border),
      ),
      title: Text(
        'Dismiss alert?',
        style: text.titleMedium?.copyWith(
          color: colors.text,
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Text(
          'Are you sure you want to dismiss this notification? You can still '
          'review this event in History.',
          style: text.bodyMedium?.copyWith(color: colors.muted, height: 1.4),
        ),
      ),
      actions: [
        OutlinedButton(
          key: const Key('dismiss-cancel'),
          onPressed: () => Navigator.pop(context, false),
          style: alertSecondaryStyle(colors),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('dismiss-confirm'),
          onPressed: () => Navigator.pop(context, true),
          style: alertPrimaryStyle(colors.brand, colors.onBrand),
          child: const Text('Dismiss'),
        ),
      ],
    );
  }
}
