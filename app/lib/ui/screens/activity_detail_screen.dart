import 'package:flutter/material.dart';

import '../../history/history_period.dart';
import '../../history/history_repository.dart';
import '../../theme/app_theme.dart';
import '../format.dart';
import '../widgets/analytics.dart';
import '../widgets/bar_chart.dart';
import '../widgets/cards.dart';
import '../widgets/donut_chart.dart';

/// Time spent in the activities reported by the telemetry. The app adds no
/// activities, steps or calories of its own.
class ActivityDetailScreen extends StatelessWidget {
  const ActivityDetailScreen({super.key});

  @override
  Widget build(BuildContext context) => AnalyticsScreen(
    title: 'Activity',
    header: (context, app) => [
      CurrentReading(
        label: 'Current activity',
        value: app.monitor.current?.activity,
        unit: '',
        color: context.palette.activity,
        measuredAt: app.monitor.history.latestSegment?.end,
      ),
    ],
    body: (context, app, data) {
      final muted = context.palette.muted;
      final history = app.monitor.history;
      final period = data.period;
      final segments = history.segments(period.start, period.end);
      final totals = _totals(segments);
      final recorded = totals.values.fold(Duration.zero, (a, b) => a + b);
      final showTimeline =
          period.range == HistoryRange.live || period.range == HistoryRange.day;

      return [
        SectionCard(
          title: 'Time by activity',
          children: [
            if (totals.isEmpty)
              EmptyChart(data.emptyMessage)
            else ...[
              Center(
                child: DonutChart(
                  center: durationLabel(recorded),
                  parts: [
                    for (final entry in totals.entries)
                      BarPart(
                        entry.key,
                        activityColor(context, entry.key),
                        entry.value.inSeconds.toDouble(),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              for (final entry in totals.entries)
                InfoRow(
                  icon: Icons.circle,
                  color: activityColor(context, entry.key),
                  label: entry.key,
                  value: recorded.inSeconds == 0
                      ? durationLabel(entry.value)
                      : '${durationLabel(entry.value)} • '
                            '${(entry.value.inSeconds * 100 / recorded.inSeconds).round()}%',
                ),
            ],
          ],
        ),
        if (showTimeline)
          SectionCard(
            title: 'Timeline',
            children: [
              _Timeline(period: period, segments: segments),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    hourLabel(period.start),
                    style: TextStyle(color: muted, fontSize: 11),
                  ),
                  Text(
                    hourLabel(period.end),
                    style: TextStyle(color: muted, fontSize: 11),
                  ),
                ],
              ),
            ],
          ),
        if (!data.live)
          SectionCard(
            title: switch (period.range) {
              HistoryRange.day => 'Activity by hour (minutes)',
              HistoryRange.year => 'Activity by month',
              _ => 'Activity by day',
            },
            children: [
              if (segments.isEmpty)
                Text(data.emptyMessage, style: TextStyle(color: muted))
              else
                StackedBarChart(
                  groups: _groups(context, history, period),
                  format: (seconds) =>
                      durationLabel(Duration(seconds: seconds.round())),
                  semanticLabel: 'Activity comparison chart',
                ),
            ],
          ),
        _comparison(context, history),
        SectionCard(
          title: 'Activity records',
          children: [
            ReadingList(
              empty: data.emptyMessage,
              rows: [
                for (final segment in segments.reversed)
                  (
                    '${dateTimeLabel(segment.start)} to '
                        '${clockLabel(segment.end)}',
                    '${segment.activity} • ${durationLabel(segment.duration)}',
                  ),
              ],
            ),
          ],
        ),
      ];
    },
  );

  /// Time per activity, longest first.
  static Map<String, Duration> _totals(List<ActivitySegment> segments) {
    final totals = <String, Duration>{};
    for (final segment in segments) {
      totals[segment.activity] =
          (totals[segment.activity] ?? Duration.zero) + segment.duration;
    }
    final sorted = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Map.fromEntries(sorted);
  }

  List<BarGroup> _groups(
    BuildContext context,
    HistoryRepository history,
    Period period,
  ) {
    final start = period.start;
    final edges = <DateTime>[start];
    while (edges.last.isBefore(period.end)) {
      final last = edges.last;
      edges.add(switch (period.range) {
        HistoryRange.day => last.add(const Duration(hours: 1)),
        HistoryRange.year => DateTime(last.year, last.month + 1),
        _ => DateTime(last.year, last.month, last.day + 1),
      });
    }
    return [
      for (var i = 0; i + 1 < edges.length; i++)
        BarGroup(
          switch (period.range) {
            HistoryRange.day => '${edges[i].hour}',
            HistoryRange.week => weekdayLabel(edges[i]),
            HistoryRange.year => shortDate(edges[i]).split(' ').last,
            _ => '${edges[i].day}',
          },
          switch (period.range) {
            HistoryRange.day =>
              '${hourLabel(edges[i])}–${hourLabel(edges[i + 1])}',
            HistoryRange.year => '${shortDate(edges[i]).split(' ').last} '
                '${edges[i].year}',
            _ => '${weekdayLabel(edges[i])} ${shortDate(edges[i])}',
          },
          [
            for (final entry in _totals(
              history.segments(edges[i], edges[i + 1]),
            ).entries)
              BarPart(
                entry.key,
                activityColor(context, entry.key),
                entry.value.inSeconds.toDouble(),
              ),
          ],
        ),
    ];
  }

  /// Today against yesterday and this week against last week.
  Widget _comparison(BuildContext context, HistoryRepository history) {
    final now = DateTime.now();
    final muted = context.palette.muted;

    List<Widget> compare(String current, String previous, HistoryRange range) {
      final period = Period.containing(range, now);
      final before = period.previous;
      final a = _totals(history.segments(period.start, period.end));
      final b = _totals(history.segments(before.start, before.end));
      final names = {...a.keys, ...b.keys};
      return [
        const SizedBox(height: 8),
        Text(
          '$current and $previous',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        if (names.isEmpty)
          Text('No activity recorded.', style: TextStyle(color: muted)),
        for (final name in names)
          InfoRow(
            icon: Icons.circle,
            color: activityColor(context, name),
            label: name,
            value:
                '$current ${durationLabel(a[name] ?? Duration.zero)} • '
                '$previous ${durationLabel(b[name] ?? Duration.zero)}',
          ),
      ];
    }

    return SectionCard(
      title: 'Comparisons',
      children: [
        ...compare('Today', 'Yesterday', HistoryRange.day),
        ...compare('This week', 'Last week', HistoryRange.week),
      ],
    );
  }
}

/// Coloured blocks showing when each activity happened.
class _Timeline extends StatelessWidget {
  const _Timeline({required this.period, required this.segments});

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
