import 'package:flutter/material.dart';

import '../../history/history_period.dart';
import '../../history/history_repository.dart';
import '../../theme/app_theme.dart';
import '../format.dart';

/// Time per activity, longest first.
Map<String, Duration> totalsByActivity(List<ActivitySegment> segments) {
  final totals = <String, Duration>{};
  for (final segment in segments) {
    totals[segment.activity] =
        (totals[segment.activity] ?? Duration.zero) + segment.duration;
  }
  final sorted = totals.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  return Map.fromEntries(sorted);
}

/// Coloured blocks showing when each activity happened.
class ActivityTimeline extends StatelessWidget {
  const ActivityTimeline({
    super.key,
    required this.period,
    required this.segments,
  });

  final Period period;
  final List<ActivitySegment> segments;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Activity timeline',
    child: ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: CustomPaint(
        size: const Size(double.infinity, 26),
        painter: _TimelinePainter(
          period,
          [
            for (final segment in segments)
              (segment, activityColor(context, segment.activity)),
          ],
          context.palette.cardAlt,
        ),
      ),
    ),
  );
}

class _TimelinePainter extends CustomPainter {
  _TimelinePainter(this.period, this.blocks, this.background);

  final Period period;
  final List<(ActivitySegment, Color)> blocks;
  final Color background;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    final span = period.end.difference(period.start).inMilliseconds;
    if (span <= 0) return;
    double xOf(DateTime time) =>
        time.difference(period.start).inMilliseconds / span * size.width;
    for (final (segment, color) in blocks) {
      final left = xOf(segment.start);
      final right = xOf(segment.end);
      // Very short periods stay visible.
      canvas.drawRect(
        Rect.fromLTRB(left, 0, right < left + 1.5 ? left + 1.5 : right, 26),
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_TimelinePainter oldDelegate) => true;
}
