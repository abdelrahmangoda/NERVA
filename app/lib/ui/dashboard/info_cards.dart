import 'package:flutter/material.dart';

import '../../health/status.dart';
import '../../theme/app_theme.dart';
import '../icons/app_icon.dart';
import 'dash_card.dart';

Widget _chevron(BuildContext context) =>
    AppIcon(AppGlyph.chevronRight, size: 14, color: context.palette.text);

/// Heart rate or SpO₂: a large value with a short label and severity dot.
class VitalCard extends StatefulWidget {
  const VitalCard({
    super.key,
    this.glyph,
    this.iconData,
    required this.title,
    required this.value,
    required this.unit,
    required this.label,
    required this.onTap,
    this.placeholderText,
  }) : assert(glyph != null || iconData != null);

  final AppGlyph? glyph;
  final IconData? iconData;
  final String title;
  final num? value;
  final String unit;
  final VitalLabel label;
  final VoidCallback onTap;
  final String? placeholderText;

  @override
  State<VitalCard> createState() => _VitalCardState();
}

class _VitalCardState extends State<VitalCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _blink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 550),
  );

  @override
  void initState() {
    super.initState();
    _syncBlink();
  }

  @override
  void didUpdateWidget(VitalCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.label.severity != widget.label.severity) {
      _syncBlink();
    }
  }

  void _syncBlink() {
    if (widget.label.severity == VitalSeverity.critical) {
      if (!_blink.isAnimating) _blink.repeat(reverse: true);
    } else {
      _blink.stop();
      _blink.value = 0;
    }
  }

  @override
  void dispose() {
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final severity = widget.label.severity;
    final dotColor = switch (severity) {
      VitalSeverity.normal => const Color(0xFF22C55E),
      VitalSeverity.warning => const Color(0xFFF59E0B),
      VitalSeverity.critical => palette.emergencyFill,
      VitalSeverity.none => palette.muted,
    };
    final chip = switch (severity) {
      VitalSeverity.critical => palette.emergencyFill,
      VitalSeverity.warning => palette.warning,
      _ => widget.label.alert ? palette.warning : palette.chip,
    };
    final onChip = switch (severity) {
      VitalSeverity.critical => palette.onEmergency,
      VitalSeverity.warning => palette.onSeverity,
      _ => widget.label.alert ? palette.onSeverity : palette.onChip,
    };
    final iconColor = severity == VitalSeverity.critical
        ? palette.emergencyFill
        : severity == VitalSeverity.warning
            ? palette.warning
            : palette.accent;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return AnimatedBuilder(
      animation: _blink,
      builder: (context, _) {
        final pulse = severity == VitalSeverity.critical && !reduceMotion
            ? _blink.value
            : 0.0;
        final cardContent = DashCard(
          onTap: widget.onTap,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Opacity(
                  opacity: severity == VitalSeverity.critical && !reduceMotion
                      ? 0.45 + 0.55 * (1.0 - pulse)
                      : 1.0,
                  child: widget.glyph != null
                      ? AppIcon(
                          widget.glyph!,
                          size: 37,
                          color: iconColor,
                          accent: palette.card,
                        )
                      : Icon(widget.iconData, size: 37, color: iconColor),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.title,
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
                          text: widget.value == null
                              ? (widget.placeholderText ?? '—')
                              : widget.value is double
                                  ? (widget.value as double).toStringAsFixed(1)
                                  : widget.value.toString(),
                          children: [
                            if (widget.value != null ||
                                widget.placeholderText == null)
                              TextSpan(
                                text: ' ${widget.unit}',
                                style: const TextStyle(fontSize: 14),
                              ),
                          ],
                        ),
                        style: TextStyle(
                          fontSize: widget.value == null &&
                                  widget.placeholderText != null
                              ? 16
                              : 22,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                          color: widget.value == null
                              ? (widget.placeholderText != null
                                    ? palette.accent
                                    : palette.muted)
                              : severity == VitalSeverity.critical
                                  ? palette.emergencyFill
                                  : palette.text,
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
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: severity == VitalSeverity.critical ||
                                      severity == VitalSeverity.warning
                                  ? onChip
                                  : dotColor,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              widget.label.text,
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

        if (severity != VitalSeverity.critical) return cardContent;
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(kDashRadius),
            border: Border.all(
              color: palette.emergencyFill.withValues(alpha: 0.35 + 0.65 * pulse),
              width: 2,
            ),
          ),
          child: cardContent,
        );
      },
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
