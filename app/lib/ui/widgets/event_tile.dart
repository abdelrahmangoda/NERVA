import 'package:flutter/material.dart';

import '../../models/safety_event.dart';
import '../../theme/app_theme.dart';
import 'cards.dart';
import 'severity.dart';

/// One safety event in a list.
class EventTile extends StatelessWidget {
  const EventTile({
    super.key,
    required this.event,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final SafetyEvent event;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final severity = Severity.of(event.risk);
    final muted = context.palette.muted;
    return VitaCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          SeverityIcon(severity, icon: event.manual ? Icons.sos : null),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SeverityBadge(severity),
                const SizedBox(height: 6),
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(subtitle, style: TextStyle(color: muted, fontSize: 13)),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: muted),
        ],
      ),
    );
  }
}
