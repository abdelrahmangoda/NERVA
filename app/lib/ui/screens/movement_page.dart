import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../health/movement.dart';
import '../../health/status.dart';
import '../../history/bucket.dart';
import '../../history/history_period.dart';
import '../../models/telemetry.dart';
import '../../theme/app_theme.dart';
import '../format.dart';
import '../icons/app_icon.dart';
import '../navigation.dart';
import '../widgets/activity_timeline.dart';
import '../widgets/analytics.dart';
import '../widgets/bar_chart.dart';
import '../widgets/cards.dart';
import '../widgets/donut_chart.dart';
import '../widgets/event_tile.dart';
import '../widgets/trend_chart.dart';
import 'activity_detail_screen.dart';
import 'event_detail_screen.dart';
import 'fall_detail_screen.dart';
import 'gyroscope_detail_screen.dart';

/// Activity, motion and fall information over time. No steps, distance or
/// calories: the wearable does not report them.
class MovementPage extends StatelessWidget {
  const MovementPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([app.monitor, app.emergency]),
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PageHeading(
            title: 'Movement',
            subtitle: 'Activity and motion reported by the wearable',
          ),
          AnalyticsView(app: app, header: _current, body: _period),
          kGap,
          NavTile(
            key: const Key('open-activity'),
            icon: Icons.bar_chart,
            title: 'Activity records',
            subtitle: 'Comparisons and every recorded period',
            onTap: () => openScreen(context, const ActivityDetailScreen()),
          ),
          kGap,
          NavTile(
            key: const Key('open-gyroscope'),
            icon: Icons.threed_rotation,
            title: 'Gyroscope analytics',
            subtitle: 'Each axis over time',
            onTap: () => openScreen(context, const GyroscopeDetailScreen()),
          ),
        ],
      ),
    );
  }

  static List<Widget> _current(BuildContext context, AppServices app) {
    final sample = app.monitor.current;
    final activity = sample?.activity;
    final segment = app.monitor.history.latestSegment;
    final gyro = sample?.motion.gyro;
    final accel = sample?.motion.accel;
    final fall = fallState(sample);
    String axes(Axes value, int digits) =>
        'X ${value.x.toStringAsFixed(digits)} • '
        'Y ${value.y.toStringAsFixed(digits)} • '
        'Z ${value.z.toStringAsFixed(digits)}';

    return [
      AppCard(
        key: const Key('movement-current'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InfoRow(
              icon: Icons.directions_run,
              label: 'Current activity',
              value: activity ?? 'Unavailable',
            ),
            InfoRow(
              icon: Icons.timer_outlined,
              label: 'Duration',
              value: activity != null && segment?.activity == activity
                  ? '${durationLabel(segment!.duration)}, since '
                        '${clock12(segment.start)}'
                  : 'Unavailable',
            ),
            InfoRow(
              icon: Icons.speed,
              label: 'Motion intensity (rate of rotation)',
              value: gyro == null
                  ? 'Unavailable'
                  : '${gyro.magnitude.toStringAsFixed(1)} °/s',
            ),
            if (accel != null)
              InfoRow(
                icon: Icons.open_with,
                label: 'Acceleration (m/s²)',
                value: axes(accel, 2),
              ),
            InfoRow(
              icon: Icons.personal_injury_outlined,
              color:
                  fall == FallState.detected || fall == FallState.possible
                  ? context.palette.danger
                  : null,
              label: 'Fall status',
              value: fall.label,
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => openScreen(context, const FallDetailScreen()),
                child: const Text('Fall detection details'),
              ),
            ),
          ],
        ),
      ),
    ];
  }

  static List<Widget> _period(
    BuildContext context,
    AppServices app,
    AnalyticsData data,
  ) {
    final palette = context.palette;
    final history = app.monitor.history;
    final period = data.period;
    final segments = history.segments(period.start, period.end);
    final totals = totalsByActivity(segments);
    final recorded = totals.values.fold(Duration.zero, (a, b) => a + b);
    final byType = <MovementType, Duration>{};
    for (final entry in totals.entries) {
      final type = MovementType.of(entry.key);
      byType[type] = (byType[type] ?? Duration.zero) + entry.value;
    }
    final timeline =
        period.range == HistoryRange.live || period.range == HistoryRange.day;
    final events = [
      for (final event in app.emergency.events(
        simulating: app.monitor.simulating,
      ))
        if (period.contains(event.time) && MovementType.of(event.title).safety)
          event,
    ];

    bool has(Metric metric) => data.total[metric] != null;

    Widget chart(List<TrendSeries> series, String unit, {bool signed = false}) =>
        TrendChart(
          slots: data.slots,
          start: period.start,
          end: period.end,
          ticks: axisTicks(period),
          unit: unit,
          decimals: 1,
          symmetric: signed,
          floor: signed ? null : 0,
          maxGap: data.live ? const Duration(seconds: 15) : null,
          semanticLabel: 'Motion chart in $unit',
          series: series,
        );

    return [
      SectionCard(
        title: 'Activity distribution',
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
            for (final type in MovementType.values)
              if (type != MovementType.other || byType.containsKey(type))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Expanded(child: Text(type.label)),
                      Text(
                        byType.containsKey(type)
                            ? durationLabel(byType[type]!)
                            : 'Not reported',
                        style: TextStyle(color: palette.muted),
                      ),
                    ],
                  ),
                ),
          ],
        ],
      ),
      if (timeline)
        SectionCard(
          title: 'Activity timeline',
          children: [
            ActivityTimeline(period: period, segments: segments),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final time in [period.start, period.end])
                  Text(
                    hourLabel(time),
                    style: TextStyle(color: palette.muted, fontSize: 11),
                  ),
              ],
            ),
          ],
        ),
      SectionCard(
        title: 'Motion intensity (°/s)',
        children: [
          if (!has(Metric.motion))
            EmptyChart(data.emptyMessage)
          else
            chart([
              TrendSeries(
                data.live ? 'Intensity' : 'Average',
                palette.accent,
                value: (bucket) => bucket[Metric.motion]?.average,
                low: data.live
                    ? null
                    : (bucket) => bucket[Metric.motion]?.min,
                high: data.live
                    ? null
                    : (bucket) => bucket[Metric.motion]?.max,
              ),
            ], '°/s'),
        ],
      ),
      if (has(Metric.accelX))
        SectionCard(
          title: 'Acceleration (m/s²)',
          children: [
            chart([
              for (final (name, metric, color) in [
                ('X', Metric.accelX, palette.axisX),
                ('Y', Metric.accelY, palette.axisY),
                ('Z', Metric.accelZ, palette.axisZ),
              ])
                TrendSeries(
                  name,
                  color,
                  value: (bucket) => bucket[metric]?.average,
                ),
            ], 'm/s²', signed: true),
          ],
        ),
      const SectionTitle('Movement safety events'),
      if (events.isEmpty)
        AppCard(
          child: Row(
            children: [
              AppIcon(AppGlyph.shield, color: palette.muted),
              const SizedBox(width: 12),
              const Expanded(
                child: Text('No movement safety events in this period.'),
              ),
            ],
          ),
        ),
      for (final event in events.take(10)) ...[
        EventTile(
          event: event,
          title: event.title,
          subtitle: dateTimeLabel(event.time),
          onTap: () {
            app.emergency.review(event);
            openScreen(context, EventDetailScreen(eventId: event.id));
          },
        ),
        kGap,
      ],
    ];
  }
}
