import 'package:flutter/material.dart';

import '../../history/bucket.dart';
import '../../history/history_period.dart';
import '../../history/history_repository.dart';
import '../../theme/app_theme.dart';
import '../format.dart';
import '../widgets/analytics.dart';
import '../widgets/bar_chart.dart';
import '../widgets/trend_chart.dart';

/// Charge level and observed consumption. The telemetry has no charging state
/// or runtime estimate, so neither is shown.
class BatteryDetailScreen extends StatelessWidget {
  const BatteryDetailScreen({super.key});

  @override
  Widget build(BuildContext context) => AnalyticsScreen(
    title: 'Battery',
    header: (context, app) {
      final palette = context.palette;
      final battery = app.monitor.current?.battery;
      return [
        CurrentReading(
          label: 'Charge',
          value: battery?.toString(),
          unit: '%',
          color: palette.battery,
          measuredAt: app.monitor.history.latest(Metric.battery)?.time,
        ),
        if (battery != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: LinearProgressIndicator(
              value: battery / 100,
              minHeight: 10,
              borderRadius: BorderRadius.circular(8),
              color: battery <= 20 ? palette.danger : palette.battery,
              backgroundColor: palette.cardAlt,
            ),
          ),
      ];
    },
    body: (context, app, data) {
      final palette = context.palette;
      final stat = data.total[Metric.battery];
      final history = app.monitor.history;
      return [
        SectionCard(
          title: 'Charge level',
          children: [
            if (stat == null)
              EmptyChart(data.emptyMessage)
            else
              TrendChart(
                slots: data.slots,
                start: data.period.start,
                end: data.period.end,
                ticks: axisTicks(data.period),
                unit: '%',
                minSpan: 20,
                floor: 0,
                ceiling: 100,
                maxGap: data.live ? const Duration(seconds: 15) : null,
                semanticLabel: 'Battery charge chart in percent',
                series: [
                  TrendSeries(
                    data.live ? 'Charge' : 'Average',
                    palette.battery,
                    value: (bucket) => bucket[Metric.battery]?.average,
                    low: data.live
                        ? null
                        : (bucket) => bucket[Metric.battery]?.min,
                    high: data.live
                        ? null
                        : (bucket) => bucket[Metric.battery]?.max,
                  ),
                ],
              ),
          ],
        ),
        StatGrid([
          ('Lowest', stat == null ? '—' : '${stat.min.round()} %'),
          ('Average', stat == null ? '—' : '${stat.average.round()} %'),
          ('Highest', stat == null ? '—' : '${stat.max.round()} %'),
          if (!data.live)
            (
              'Charge used',
              stat == null ? '—' : '${data.total.batteryUsed.round()} %',
            ),
        ]),
        _usageCard(context, 'Daily consumption', _days(history, palette), palette),
        _usageCard(context, 'Weekly consumption', _weeks(history, palette), palette),
        SectionCard(
          title: 'Historical readings',
          children: [
            ReadingList(
              empty: data.emptyMessage,
              rows: [
                for (final slot in data.slots.reversed)
                  if (slot.data?[Metric.battery] case final Stat reading)
                    (
                      slotLabel(slot),
                      data.live
                          ? '${reading.average.round()} %'
                          : 'Average ${reading.average.round()} % • '
                                '${reading.min.round()} to ${reading.max.round()}',
                    ),
              ],
            ),
          ],
        ),
        Text(
          'Charge used adds up the drops seen while readings were arriving. '
          'Time without readings is not estimated.',
          style: TextStyle(color: palette.muted),
        ),
      ];
    },
  );

  Widget _usageCard(
    BuildContext context,
    String title,
    List<BarGroup> groups,
    VitaPalette palette,
  ) => SectionCard(
    title: title,
    children: [
      if (groups.every((group) => group.total == 0))
        Text(
          'No drop in charge recorded yet.',
          style: TextStyle(color: palette.muted),
        )
      else
        StackedBarChart(
          groups: groups,
          format: (value) => '${value.round()} %',
          semanticLabel: title,
          height: 110,
        ),
    ],
  );

  /// The last seven days, oldest first.
  List<BarGroup> _days(HistoryRepository history, VitaPalette palette) {
    final now = DateTime.now();
    return [
      for (var back = 6; back >= 0; back--)
        _usage(
          history,
          palette.battery,
          DateTime(now.year, now.month, now.day - back),
          DateTime(now.year, now.month, now.day - back + 1),
          weekdayLabel,
          (start) => '${weekdayLabel(start)} ${shortDate(start)}',
        ),
    ];
  }

  /// The last four weeks, oldest first.
  List<BarGroup> _weeks(HistoryRepository history, VitaPalette palette) {
    var period = Period.containing(HistoryRange.week, DateTime.now());
    final weeks = <Period>[];
    for (var i = 0; i < 4; i++) {
      weeks.insert(0, period);
      period = period.previous;
    }
    return [
      for (final week in weeks)
        _usage(
          history,
          palette.battery,
          week.start,
          week.end,
          shortDate,
          (start) => 'Week from ${shortDate(start)}',
        ),
    ];
  }

  BarGroup _usage(
    HistoryRepository history,
    Color color,
    DateTime start,
    DateTime end,
    String Function(DateTime) axisLabel,
    String Function(DateTime) title,
  ) {
    final used = history
        .buckets(Resolution.day, start, end)
        .fold<double>(0, (sum, bucket) => sum + bucket.batteryUsed);
    return BarGroup(axisLabel(start), title(start), [
      BarPart('Charge used', color, used),
    ]);
  }
}
