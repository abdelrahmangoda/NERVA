import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'legend.dart';

class BarPart {
  const BarPart(this.label, this.color, this.value);

  final String label;
  final Color color;
  final double value;
}

class BarGroup {
  const BarGroup(this.axisLabel, this.title, this.parts);

  /// Short label under the bar.
  final String axisLabel;

  /// Full description shown when the bar is selected.
  final String title;
  final List<BarPart> parts;

  double get total => parts.fold(0, (sum, part) => sum + part.value);
}

/// Stacked bars. Tap one to see its values underneath.
class StackedBarChart extends StatefulWidget {
  const StackedBarChart({
    super.key,
    required this.groups,
    required this.format,
    required this.semanticLabel,
    this.height = 160,
  });

  final List<BarGroup> groups;
  final String Function(double value) format;
  final String semanticLabel;
  final double height;

  @override
  State<StackedBarChart> createState() => _StackedBarChartState();
}

class _StackedBarChartState extends State<StackedBarChart> {
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final groups = widget.groups;
    final peak = groups.fold<double>(
      0,
      (most, group) => math.max(most, group.total),
    );
    BarGroup? selected;
    for (final group in groups) {
      if (group.title == _selected) selected = group;
    }
    // Label only every few bars when there are many.
    final every = math.max(1, (groups.length / 8).ceil());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Tallest bar: ${widget.format(peak)}',
          style: TextStyle(color: palette.muted, fontSize: 11),
        ),
        const SizedBox(height: 6),
        Semantics(
          label: widget.semanticLabel,
          child: SizedBox(
            height: widget.height,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final group in groups)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _selected = group.title),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1),
                        child: _Bar(
                          group: group,
                          peak: peak,
                          highlighted: group.title == _selected,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            for (var i = 0; i < groups.length; i += every)
              Expanded(
                flex: math.min(every, groups.length - i),
                child: Text(
                  groups[i].axisLabel,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  softWrap: false,
                  style: TextStyle(color: palette.muted, fontSize: 10),
                ),
              ),
          ],
        ),
        if (selected != null) ...[
          const SizedBox(height: 8),
          Container(
            key: const Key('bar-tooltip'),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: palette.floating,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: palette.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  selected.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (selected.total == 0)
                  Text(
                    'Nothing recorded',
                    style: TextStyle(color: palette.muted),
                  ),
                for (final part in selected.parts)
                  if (part.value > 0)
                    LegendLine(
                      color: part.color,
                      text: '${part.label}: ${widget.format(part.value)}',
                    ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.group,
    required this.peak,
    required this.highlighted,
  });

  final BarGroup group;
  final double peak;
  final bool highlighted;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Column(
      mainAxisAlignment: MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final part in group.parts.reversed)
          if (part.value > 0 && peak > 0)
            Container(
              height: part.value / peak * (constraints.maxHeight - 2),
              color: part.color.withValues(alpha: highlighted ? 1 : 0.8),
            ),
        Container(height: 2, color: context.palette.border),
      ],
    ),
  );
}
