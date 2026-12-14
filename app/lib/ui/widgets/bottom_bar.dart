import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../icons/app_icon.dart';
import 'design_width.dart';

/// The five destinations, always in this order from left to right.
enum AppTab {
  home('Home', AppGlyph.home),
  movement('Movement', AppGlyph.movement),
  ai('AI', AppGlyph.brain),
  history('History', AppGlyph.bars),
  settings('Settings', AppGlyph.settings);

  const AppTab(this.label, this.glyph);

  final String label;
  final AppGlyph glyph;
}

class BottomBar extends StatelessWidget {
  const BottomBar({super.key, required this.selected, required this.onSelected});

  final AppTab selected;
  final ValueChanged<AppTab> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ColoredBox(
      color: palette.background,
      child: SafeArea(
        top: false,
        child: DesignWidth(
          // The order does not mirror for right-to-left languages.
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(7, 4, 7, 7),
              child: Material(
                key: const Key('bottom-bar'),
                color: palette.nav,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                  side: Theme.of(context).brightness == Brightness.dark
                      ? BorderSide(color: palette.border)
                      : BorderSide.none,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: Row(
                    children: [
                      for (final tab in AppTab.values)
                        Expanded(
                          child: _Item(
                            tab: tab,
                            selected: tab == selected,
                            onTap: () => onSelected(tab),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.tab, required this.selected, required this.onTap});

  final AppTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = selected ? palette.onNavSelected : palette.onNav;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        key: Key('nav-${tab.name}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? palette.navSelected : Colors.transparent,
            borderRadius: BorderRadius.circular(17),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(
                tab.glyph,
                size: 23,
                color: color,
                accent: selected ? palette.navSelected : palette.nav,
              ),
              const SizedBox(height: 4),
              Text(
                tab.label,
                maxLines: 1,
                overflow: TextOverflow.clip,
                style: TextStyle(
                  fontSize: 10.5,
                  height: 1.1,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
