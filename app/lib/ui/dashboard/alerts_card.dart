import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../icons/app_icon.dart';
import 'dash_card.dart';

/// One line of the Recent Alerts card.
class AlertLine {
  const AlertLine({
    required this.title,
    required this.time,
    required this.glyph,
    required this.onTap,
    this.color,
  });

  final String title;
  final String time;
  final AppGlyph glyph;
  final VoidCallback onTap;

  /// Severity colour of an event; other lines use the brand colour.
  final Color? color;
}

class AlertsCard extends StatelessWidget {
  const AlertsCard({super.key, required this.lines, required this.onTap});

  /// Newest first; the card shows the first two.
  final List<AlertLine> lines;

  /// Opens the full history.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DashCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(12, 11, 10, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AppIcon(AppGlyph.bell, size: 14, color: palette.accent),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Recent Alerts',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: palette.text,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          if (lines.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Text(
                'No alerts recorded.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: palette.muted),
              ),
            ),
          for (var i = 0; i < lines.length && i < 2; i++) ...[
            if (i > 0)
              Divider(height: 1, color: palette.border),
            InkWell(
              onTap: lines[i].onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Row(
                  children: [
                    AppIcon(
                      lines[i].glyph,
                      size: 15,
                      color: lines[i].color ?? palette.accent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        lines[i].title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                          color: palette.text,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      lines[i].time,
                      style: TextStyle(fontSize: 8.5, color: palette.muted),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
