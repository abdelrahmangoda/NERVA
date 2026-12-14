import 'package:flutter/material.dart';

import '../../connection/monitor_controller.dart';
import '../../theme/app_theme.dart';
import '../icons/app_icon.dart';
import 'brand.dart';
import 'connection_pill.dart';
import 'design_width.dart';

/// Logo, name and tagline, with the day or night switch, alerts and the state
/// of the connection. The device itself is managed in Settings.
class BrandHeader extends StatelessWidget {
  const BrandHeader({
    super.key,
    required this.monitor,
    required this.night,
    required this.onNightChanged,
    required this.unread,
    required this.onAlerts,
  });

  final MonitorController monitor;
  final bool night;
  final ValueChanged<bool> onNightChanged;
  final bool unread;
  final VoidCallback onAlerts;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DesignWidth(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 12, 10),
        child: Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const BrandMark(height: 32),
                    const SizedBox(width: 9),
                    Container(
                      width: 1,
                      height: 32,
                      color: palette.brandAlt.withValues(alpha: 0.6),
                    ),
                    const SizedBox(width: 9),
                    const BrandWordmark(),
                  ],
                ),
              ),
            ),
            _HeaderButton(
              key: const Key('theme-toggle'),
              label: night ? 'Switch to Day mode' : 'Switch to Night mode',
              onTap: () => onNightChanged(!night),
              width: 26,
              child: AppIcon(
                night ? AppGlyph.sun : AppGlyph.moon,
                size: 17,
                color: palette.accent,
              ),
            ),
            _HeaderButton(
              key: const Key('header-alerts'),
              label: unread ? 'Alerts, unread' : 'Alerts',
              onTap: onAlerts,
              width: 34,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  AppIcon(AppGlyph.bell, size: 22, color: palette.text),
                  if (unread)
                    Positioned(
                      key: const Key('header-unread'),
                      right: -1,
                      top: -1,
                      child: Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: palette.accent,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: palette.background,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            ConnectionPill(monitor: monitor),
          ],
        ),
      ),
    );
  }
}

class _HeaderButton extends StatelessWidget {
  const _HeaderButton({
    super.key,
    required this.label,
    required this.onTap,
    required this.width,
    required this.child,
  });

  final String label;
  final VoidCallback onTap;
  final double width;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: InkResponse(
      onTap: onTap,
      radius: 22,
      child: SizedBox(
        width: width,
        height: 40,
        child: Center(child: child),
      ),
    ),
  );
}
