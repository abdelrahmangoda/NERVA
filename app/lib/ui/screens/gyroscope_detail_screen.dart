import 'package:flutter/material.dart';

import '../../history/bucket.dart';
import '../../history/history_period.dart';
import '../../theme/app_theme.dart';
import '../format.dart';
import '../widgets/analytics.dart';
import '../widgets/cards.dart';
import '../widgets/gyro_3d_model.dart';
import '../widgets/gyro_panel.dart';
import '../widgets/trend_chart.dart';

const Map<Metric, String> _axisNames = {
  Metric.gyroX: 'X',
  Metric.gyroY: 'Y',
  Metric.gyroZ: 'Z',
};

/// What an aggregated chart shows. Signed values are never averaged, because
/// opposite rotations would cancel out.
enum _Aggregate { peakRange, movement }

class GyroscopeDetailScreen extends StatefulWidget {
  const GyroscopeDetailScreen({super.key});

  @override
  State<GyroscopeDetailScreen> createState() => _GyroscopeDetailScreenState();
}

class _GyroscopeDetailScreenState extends State<GyroscopeDetailScreen> {
  final Set<Metric> _visible = {..._axisNames.keys};
  _Aggregate _aggregate = _Aggregate.peakRange;

  Color _color(BuildContext context, Metric axis) {
    final palette = context.palette;
    return switch (axis) {
      Metric.gyroX => palette.axisX,
      Metric.gyroY => palette.axisY,
      _ => palette.axisZ,
    };
  }

  @override
  Widget build(BuildContext context) => AnalyticsScreen(
    title: 'Gyroscope',
    initialRange: HistoryRange.live,
    liveWindow: const Duration(minutes: 1),
    header: (context, app) {
      final measured = app.monitor.history.latest(Metric.gyroX)?.time;
      return [
        AppCard(
          child: Gyro3DView(motion: app.monitor.current?.motion),
        ),
        const SizedBox(height: 10),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GyroValues(current: app.monitor.current?.motion.gyro),
              const SizedBox(height: 8),
              Text(
                measured == null
                    ? 'No measurement recorded yet'
                    : 'Last measured ${dateTimeLabel(measured)}',
                style: TextStyle(color: context.palette.muted, fontSize: 12),
              ),
            ],
          ),
        ),
      ];
    },
    body: (context, app, data) {
      final muted = context.palette.muted;
      final hasData = _axisNames.keys.any((axis) => data.total[axis] != null);
      final movement = !data.live && _aggregate == _Aggregate.movement;
      return [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in _axisNames.entries)
                FilterChip(
                  key: Key('axis-${entry.value.toLowerCase()}'),
                  label: Text('${entry.value} axis'),
                  selected: _visible.contains(entry.key),
                  showCheckmark: false,
                  avatar: CircleAvatar(
                    radius: 6,
                    backgroundColor: _visible.contains(entry.key)
                        ? _color(context, entry.key)
                        : muted,
                  ),
                  onSelected: (on) => setState(() {
                    if (on) {
                      _visible.add(entry.key);
                    } else {
                      _visible.remove(entry.key);
                    }
                  }),
                ),
            ],
          ),
        ),
        if (!data.live)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SegmentedButton<_Aggregate>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: _Aggregate.peakRange,
                  label: Text('Peak range'),
                ),
                ButtonSegment(
                  value: _Aggregate.movement,
                  label: Text('Average movement'),
                ),
              ],
              selected: {_aggregate},
              onSelectionChanged: (selection) =>
                  setState(() => _aggregate = selection.first),
            ),
          ),
        SectionCard(
          title: 'Angular velocity (°/s)',
          children: [
            if (!hasData)
              EmptyChart(data.emptyMessage)
            else if (_visible.isEmpty)
              const EmptyChart('Turn on at least one axis.')
            else
              TrendChart(
                slots: data.slots,
                start: data.period.start,
                end: data.period.end,
                ticks: axisTicks(data.period),
                unit: '°/s',
                height: 280,
                decimals: 1,
                symmetric: !movement,
                floor: movement ? 0 : null,
                maxGap: data.live ? const Duration(seconds: 15) : null,
                semanticLabel: 'Three-axis angular velocity chart',
                series: [
                  for (final entry in _axisNames.entries)
                    if (_visible.contains(entry.key))
                      TrendSeries(
                        entry.value,
                        _color(context, entry.key),
                        value: data.live
                            ? (bucket) => bucket[entry.key]?.average
                            : movement
                            ? (bucket) => bucket[entry.key]?.meanAbs
                            : null,
                        low: data.live || movement
                            ? null
                            : (bucket) => bucket[entry.key]?.min,
                        high: data.live || movement
                            ? null
                            : (bucket) => bucket[entry.key]?.max,
                      ),
                ],
              ),
            if (hasData && !data.live) ...[
              const SizedBox(height: 6),
              Text(
                movement
                    ? 'Average size of rotation, ignoring direction.'
                    : 'Band from the strongest negative to the strongest '
                          'positive rotation.',
                style: TextStyle(color: muted, fontSize: 12),
              ),
            ],
          ],
        ),
        const SectionTitle('Maximum absolute angular velocity'),
        StatGrid([
          for (final entry in _axisNames.entries)
            (
              '${entry.value} axis',
              data.total[entry.key] == null
                  ? '—'
                  : '${data.total[entry.key]!.peakAbs.toStringAsFixed(1)} °/s',
            ),
        ]),
        SectionCard(
          title: 'Historical motion readings',
          children: [
            ReadingList(
              empty: data.emptyMessage,
              rows: [
                for (final slot in data.slots.reversed)
                  if (_describe(slot, data.live) case final String text)
                    (slotLabel(slot), text),
              ],
            ),
          ],
        ),
        Text(
          'Angular velocity is how fast the wearable is rotating around each of '
          'its own axes. Positive and negative are opposite directions.',
          style: TextStyle(color: muted),
        ),
      ];
    },
  );

  String? _describe(Slot slot, bool live) {
    final parts = [
      for (final entry in _axisNames.entries)
        if (slot.data?[entry.key] case final Stat stat)
          '${entry.value} '
              '${(live ? stat.average : stat.peakAbs).toStringAsFixed(1)}',
    ];
    if (parts.isEmpty) return null;
    return '${live ? '' : 'Peak '}${parts.join(' • ')} °/s';
  }
}
