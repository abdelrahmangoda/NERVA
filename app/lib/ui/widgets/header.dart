import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// The VitaSense wordmark shown in the app bar.
class BrandChip extends StatelessWidget {
  const BrandChip({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final gradient = LinearGradient(colors: [palette.spo2, palette.heartRate]);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: palette.card,
        border: Border.all(color: palette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: gradient,
            ),
            child: Icon(
              Icons.favorite_rounded,
              size: 18,
              color: palette.background,
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ShaderMask(
                  shaderCallback: gradient.createShader,
                  child: const Text(
                    'VitaSense',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
                Text(
                  'Smart safety monitoring',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: palette.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Day/Night switch with a thumb that slides between the two icons.
class ThemeToggle extends StatelessWidget {
  const ThemeToggle({super.key, required this.night, required this.onChanged});

  static const double _slot = 38;
  static const Duration _duration = Duration(milliseconds: 240);

  final bool night;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final onThumb = Theme.of(context).colorScheme.onPrimary;
    Widget option({
      required Key key,
      required String label,
      required IconData icon,
      required bool value,
    }) => Semantics(
      button: true,
      selected: night == value,
      label: label,
      child: InkWell(
        key: key,
        onTap: () => onChanged(value),
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: _slot,
          height: _slot,
          child: Icon(
            icon,
            size: 18,
            color: night == value ? onThumb : palette.muted,
          ),
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: palette.card,
        border: Border.all(color: palette.border),
      ),
      child: SizedBox(
        width: _slot * 2,
        height: _slot,
        child: Stack(
          children: [
            AnimatedAlign(
              duration: _duration,
              curve: Curves.easeOutCubic,
              alignment: night ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: _slot,
                height: _slot,
                decoration: BoxDecoration(
                  color: palette.accent,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Material(
              type: MaterialType.transparency,
              child: Row(
                children: [
                  option(
                    key: const Key('theme-day'),
                    label: 'Day mode',
                    icon: Icons.light_mode_rounded,
                    value: false,
                  ),
                  option(
                    key: const Key('theme-night'),
                    label: 'Night mode',
                    icon: Icons.dark_mode_rounded,
                    value: true,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
