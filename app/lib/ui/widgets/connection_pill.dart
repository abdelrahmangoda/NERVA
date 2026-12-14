import 'package:flutter/material.dart';

import '../../connection/monitor_controller.dart';
import '../../theme/app_theme.dart';
import '../icons/app_icon.dart';

/// Short wording for the real state of the data source. The wearable is only
/// reached over Wi-Fi; "Connected" means a valid sample has arrived.
String connectionSummary(MonitorController monitor) {
  if (monitor.simulating) return 'Simulated';
  return switch (monitor.phase) {
    ConnectionPhase.connected => 'Wi-Fi Connected',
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
    final connected =
        !monitor.simulating && monitor.phase == ConnectionPhase.connected;
    final foreground = connected
        ? palette.onNavSelected
        : monitor.simulating
        ? palette.warning
        : palette.muted;
    final night = Theme.of(context).brightness == Brightness.dark;
    final filled = connected && !night;
    final textColor = filled ? palette.onHero : foreground;
    return Semantics(
      label: 'Connection: ${connectionSummary(monitor)}',
      excludeSemantics: true,
      child: Container(
        height: 26,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(
          color: filled
              ? palette.hero
              : connected
              ? palette.chip
              : null,
          borderRadius: BorderRadius.circular(999),
          border: connected
              ? null
              : Border.all(color: foreground.withValues(alpha: 0.55)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(
              connected
                  ? AppGlyph.wifi
                  : monitor.simulating
                  ? AppGlyph.pulse
                  : AppGlyph.wifiOff,
              size: 12,
              color: textColor,
            ),
            const SizedBox(width: 5),
            Text(
              connectionSummary(monitor),
              key: const Key('connection-status'),
              maxLines: 1,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
