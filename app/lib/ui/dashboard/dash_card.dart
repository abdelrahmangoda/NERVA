import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

const double kDashRadius = 17;
const double kDashGap = 10;

/// A light dashboard card with a soft shadow, as in the approved design.
class DashCard extends StatelessWidget {
  const DashCard({super.key, required this.child, this.onTap, this.padding});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final radius = BorderRadius.circular(kDashRadius);
    final content = Padding(
      padding: padding ?? const EdgeInsets.fromLTRB(14, 11, 10, 10),
      child: child,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: palette.shadow,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: palette.card,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: palette.surfaceLine),
        ),
        clipBehavior: Clip.antiAlias,
        child: onTap == null ? content : InkWell(onTap: onTap, child: content),
      ),
    );
  }
}
