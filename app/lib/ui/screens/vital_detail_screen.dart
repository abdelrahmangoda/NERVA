import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../history/bucket.dart';
import '../../history/history_period.dart';
import '../../theme/app_theme.dart';
import '../format.dart';
import '../navigation.dart';
import '../widgets/analytics.dart';
import '../widgets/cards.dart';
import '../widgets/limits_dialog.dart';
import '../widgets/trend_chart.dart';
import 'event_detail_screen.dart';

enum VitalKind { heartRate, spo2 }

/// Analytics for heart rate or SpO₂.
class VitalDetailScreen extends StatelessWidget {
  const VitalDetailScreen.heartRate({super.key}) : kind = VitalKind.heartRate;

  const VitalDetailScreen.spo2({super.key}) : kind = VitalKind.spo2;

  final VitalKind kind;

  bool get _heart => kind == VitalKind.heartRate;
  Metric get _metric => _heart ? Metric.heartRate : Metric.spo2;
  String get _unit => _heart ? 'BPM' : '%';
  Color _color(VitaPalette palette) =>
      _heart ? palette.heartRate : palette.spo2;

  Future<void> _editLimits(BuildContext context, AppServices app) async {
    final settings = app.settings;
    final values = await showDialog<List<int?>>(
      context: context,
      builder: (_) => LimitsDialog(
        fields: _heart
            ? [
                LimitField('Lower limit (BPM)', settings.heartRateLow, 20, 250),
                LimitField(
                  'Upper limit (BPM)',
                  settings.heartRateHigh,
                  20,
                  250,
                ),
              ]
            : [LimitField('Lower limit (%)', settings.spo2Low, 50, 100)],
      ),
    );
    if (values == null) return;
    if (_heart) {
      settings.setHeartRateLimits(low: values[0], high: values[1]);
    } else {
      settings.setSpo2Limit(values[0]);
    }
  }

  @override
  Widget build(BuildContext context) => AnalyticsScreen(
    title: _heart ? 'Heart rate' : 'Blood oxygen (SpO₂)',
    header: (context, app) {
      final sample = app.monitor.current;
      final value = sample == null ? null : _metric.of(sample);
      return [
        CurrentReading(
          label: 'Current',
          value: value?.toString(),
          unit: _unit,
          color: _color(context.palette),
          measuredAt: app.monitor.history.latest(_metric)?.time,
        ),
      ];
    },
    body: (context, app, data) {
      final color = _color(context.palette);
      final stat = data.total[_metric];
      return [
        SectionCard(
          title: _heart ? 'Heart-rate trend' : 'Oxygen saturation trend',
          children: [
            if (stat == null)
              EmptyChart(data.emptyMessage)
            else
              TrendChart(
                slots: data.slots,
                start: data.period.start,
                end: data.period.end,
                ticks: axisTicks(data.period),
                unit: _unit,
                minSpan: _heart ? 20 : 8,
                floor: 0,
                ceiling: _heart ? null : 100,
                maxGap: data.live ? const Duration(seconds: 15) : null,
                semanticLabel: 'Trend chart in $_unit',
                series: [
                  TrendSeries(
                    data.live ? 'Reading' : 'Average',
                    color,
                    value: (bucket) => bucket[_metric]?.average,
                    low: data.live ? null : (bucket) => bucket[_metric]?.min,
                    high: data.live ? null : (bucket) => bucket[_metric]?.max,
                  ),
                ],
              ),
            if (stat != null) ...[
              const SizedBox(height: 6),
              Text(
                data.live
                    ? 'Tap the chart to read a point.'
                    : 'Line: average. Shading: lowest to highest. Tap to read '
                          'a point.',
                style: TextStyle(color: context.palette.muted, fontSize: 12),
              ),
            ],
          ],
        ),
        StatGrid([
          ('Minimum', stat == null ? '—' : '${stat.min.round()} $_unit'),
          (
            'Average',
            stat == null ? '—' : '${stat.average.toStringAsFixed(1)} $_unit',
          ),
          ('Maximum', stat == null ? '—' : '${stat.max.round()} $_unit'),
        ]),
        _limitsCard(context, app, data),
        _eventsCard(context, app, data),
        SectionCard(
          title: 'Historical readings',
          children: [
            ReadingList(
              empty: data.emptyMessage,
              rows: [
                for (final slot in data.slots.reversed)
                  if (slot.data?[_metric] case final Stat reading)
                    (
                      slotLabel(slot),
                      data.live
                          ? '${reading.average.round()} $_unit'
                          : 'Average ${reading.average.round()} $_unit • '
                                '${reading.min.round()} to ${reading.max.round()}',
                    ),
              ],
            ),
          ],
        ),
        Text(
          _heart
              ? 'BPM is heartbeats per minute. Wearable readings are not '
                    'medical measurements.'
              : 'SpO₂ is the estimated share of haemoglobin carrying oxygen. '
                    'Wrist and finger sensors are affected by movement and fit, '
                    'and are not medical measurements.',
          style: TextStyle(color: context.palette.muted),
        ),
      ];
    },
  );

  Widget _limitsCard(BuildContext context, AppServices app, AnalyticsData data) {
    final settings = app.settings;
    final low = _heart ? settings.heartRateLow : settings.spo2Low;
    final high = _heart ? settings.heartRateHigh : null;
    final isSet = low != null || high != null;
    final found = isSet
        ? excursions(data.slots, _metric, low: low, high: high)
        : const <Excursion>[];
    final limits = [
      if (low != null) 'below $low $_unit',
      if (high != null) 'above $high $_unit',
    ].join(' or ');

    return SectionCard(
      title: _heart ? 'Readings past your limits' : 'Low-oxygen readings',
      children: [
        Text(
          isSet
              ? 'Listing readings $limits, as set by you.'
              : 'No limit set. The app does not decide what is abnormal.',
          style: TextStyle(color: context.palette.muted),
        ),
        if (isSet && found.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('None in this period.'),
          ),
        if (found.isNotEmpty)
          ReadingList(
            empty: '',
            rows: [
              for (final item in found.reversed)
                (
                  item.start == item.end
                      ? dateTimeLabel(item.start)
                      : '${dateTimeLabel(item.start)} to '
                            '${dateTimeLabel(item.end)}',
                  [
                    if (item.lowest != null)
                      'Lowest ${item.lowest!.round()} $_unit',
                    if (item.highest != null)
                      'Highest ${item.highest!.round()} $_unit',
                  ].join(' • '),
                ),
            ],
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const Key('set-limits'),
            onPressed: () => _editLimits(context, app),
            child: Text(isSet ? 'Change limits' : 'Set limits'),
          ),
        ),
      ],
    );
  }

  /// Warnings the device raised, with this reading at that moment. The device
  /// reports one overall risk level, not which reading caused it.
  Widget _eventsCard(BuildContext context, AppServices app, AnalyticsData data) {
    final events = [
      for (final event in app.emergency.events(
        simulating: app.monitor.simulating,
      ))
        if (data.period.contains(event.time) &&
            (_heart ? event.heartRate : event.spo2) != null)
          event,
    ];
    return SectionCard(
      title: 'Device warnings',
      children: [
        if (events.isEmpty)
          Text(
            'No device warnings with a reading in this period.',
            style: TextStyle(color: context.palette.muted),
          ),
        for (final event in events.take(10))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: NavTile(
              icon: Icons.warning_amber_rounded,
              color: riskColor(context, event.risk),
              title:
                  '${_heart ? event.heartRate : event.spo2} $_unit at the time',
              subtitle: '${event.risk.wire} • ${dateTimeLabel(event.time)}',
              onTap: () {
                app.emergency.review(event);
                openScreen(context, EventDetailScreen(eventId: event.id));
              },
            ),
          ),
      ],
    );
  }
}
