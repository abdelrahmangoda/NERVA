import 'package:flutter/material.dart';

import '../../health/status.dart';
import '../../theme/app_theme.dart';
import '../icons/app_icon.dart';
import 'dash_card.dart';

Widget _chevron(BuildContext context) =>
    AppIcon(AppGlyph.chevronRight, size: 14, color: context.palette.text);

/// Heart rate or SpO₂: a large value with a short label.
class VitalCard extends StatelessWidget {
  const VitalCard({
    super.key,
    required this.glyph,
    required this.title,
    required this.value,
    required this.unit,
    required this.label,
    required this.onTap,
  });

  final AppGlyph glyph;
  final String title;
  final int? value;
  final String unit;
  final VitalLabel label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final chip = label.alert ? palette.warning : palette.chip;
    final onChip = label.alert ? palette.onSeverity : palette.onChip;
    return DashCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: AppIcon(
              glyph,
              size: 37,
              color: palette.accent,
              accent: palette.card,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: palette.text,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text.rich(
                    TextSpan(
                      text: value?.toString() ?? '—',
                      children: [
                        TextSpan(
                          text: ' $unit',
                          style: const TextStyle(fontSize: 14),
                        ),
                      ],
                    ),
                    style: TextStyle(
                      fontSize: 22,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                      color: value == null ? palette.muted : palette.text,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: chip,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIcon(AppGlyph.pulse, size: 10, color: onChip),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          label.text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: onChip,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _chevron(context),
        ],
      ),
    );
  }
}

/// Activity or fall detection: a state with a line of context.
class StateCard extends StatelessWidget {
  const StateCard({
    super.key,
    required this.glyph,
    required this.title,
    required this.value,
    required this.detail,
    required this.onTap,
    this.alert = false,
    this.muted = false,
  });

  final AppGlyph glyph;
  final String title;
  final String value;
  final String detail;
  final VoidCallback onTap;

  /// Shows the value in the warning colour.
  final bool alert;

  /// The value is not available.
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DashCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: AppIcon(
              glyph,
              size: 34,
              color: alert ? palette.danger : palette.accent,
              accent: palette.card,
            ),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: palette.text,
                  ),
                ),
                SizedBox(
                  height: 24,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: alert
                            ? palette.danger
                            : muted
                            ? palette.muted
                            : palette.text,
                      ),
                    ),
                  ),
                ),
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10.5, color: palette.text),
                ),
              ],
            ),
          ),
          _chevron(context),
        ],
      ),
    );
  }
}
