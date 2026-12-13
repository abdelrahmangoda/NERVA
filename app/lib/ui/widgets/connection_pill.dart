import 'package:flutter/material.dart';

import '../../connection/monitor_controller.dart';
import '../../theme/app_theme.dart';

/// Short wording for the current data source.
String connectionSummary(MonitorController monitor) {
  if (monitor.simulating) return 'Simulated data';
  return switch (monitor.phase) {
    ConnectionPhase.connected => 'Connected',
    ConnectionPhase.connecting => 'Connecting…',
    ConnectionPhase.reconnecting => 'Reconnecting…',
    ConnectionPhase.disconnected => 'Disconnected',
  };
}

/// Read-only status indicator. Configuration lives in Settings.
class ConnectionPill extends StatelessWidget {
  const ConnectionPill({super.key, required this.monitor});

  final MonitorController monitor;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = monitor.simulating
        ? palette.warning
        : monitor.phase == ConnectionPhase.connected
        ? palette.success
        : palette.muted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: 9, color: color),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              connectionSummary(monitor),
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
