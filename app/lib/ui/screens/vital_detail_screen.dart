import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../history/bucket.dart';
import '../../history/history_period.dart';
import '../../theme/app_theme.dart';
import '../format.dart';
import '../navigation.dart';
import '../widgets/analytics.dart';
import '../widgets/event_tile.dart';
import '../widgets/limits_dialog.dart';
import '../widgets/trend_chart.dart';
import 'event_detail_screen.dart';

enum VitalKind { heartRate, spo2, temperature, humidity }

/// Analytics for heart rate, SpO₂, temperature, or humidity.
class VitalDetailScreen extends StatelessWidget {
  const VitalDetailScreen.heartRate({super.key}) : kind = VitalKind.heartRate;

  const VitalDetailScreen.spo2({super.key}) : kind = VitalKind.spo2;

  const VitalDetailScreen.temperature({super.key})
    : kind = VitalKind.temperature;

  const VitalDetailScreen.humidity({super.key}) : kind = VitalKind.humidity;

  final VitalKind kind;

  bool get _heart => kind == VitalKind.heartRate;
  bool get _hasLimits =>
      kind == VitalKind.heartRate || kind == VitalKind.spo2;

  Metric get _metric => switch (kind) {
    VitalKind.heartRate => Metric.heartRate,
    VitalKind.spo2 => Metric.spo2,
    VitalKind.temperature => Metric.temperature,
    VitalKind.humidity => Metric.humidity,
  };

  String get _unit => switch (kind) {
    VitalKind.heartRate => 'BPM',
    VitalKind.spo2 => '%',
    VitalKind.temperature => '°C',
    VitalKind.humidity => '%',
  };

  Color _color(AppPalette palette) => switch (kind) {
    VitalKind.heartRate => palette.heartRate,
    VitalKind.spo2 => palette.spo2,
    VitalKind.temperature => const Color(0xFFF59E0B),
    VitalKind.humidity => const Color(0xFF38BDF8),
  };

  String _formatVal(num v) =>
      (kind == VitalKind.temperature || kind == VitalKind.humidity)
          ? v.toDouble().toStringAsFixed(1)
          : v.round().toString();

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
    title: switch (kind) {
      VitalKind.heartRate => 'Heart rate',
      VitalKind.spo2 => 'Blood oxygen (SpO₂)',
      VitalKind.temperature => 'Temperature',
      VitalKind.humidity => 'Humidity',
    },
    header: (context, app) {
      final sample = app.monitor.current;
      final value = sample == null ? null : _metric.of(sample);
      return [
        CurrentReading(
          label: 'Current',
          value: value == null ? null : _formatVal(value),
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
          title: switch (kind) {
            VitalKind.heartRate => 'Heart-rate trend',
            VitalKind.spo2 => 'Oxygen saturation trend',
            VitalKind.temperature => 'Temperature trend',
            VitalKind.humidity => 'Humidity trend',
          },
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
                minSpan: switch (kind) {
                  VitalKind.heartRate => 20,
                  VitalKind.spo2 => 8,
                  VitalKind.temperature => 10,
                  VitalKind.humidity => 15,
                },
                floor: kind == VitalKind.temperature ? null : 0,
                ceiling: (kind == VitalKind.spo2 || kind == VitalKind.humidity)
                    ? 100
                    : null,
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
          ('Minimum', stat == null ? '—' : '${_formatVal(stat.min)} $_unit'),
          (
            'Average',
            stat == null ? '—' : '${stat.average.toStringAsFixed(1)} $_unit',
          ),
          ('Maximum', stat == null ? '—' : '${_formatVal(stat.max)} $_unit'),
        ]),
        if (_hasLimits) _limitsCard(context, app, data),
        if (_hasLimits) _eventsCard(context, app, data),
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
                          ? '${_formatVal(reading.average)} $_unit'
                          : 'Average ${_formatVal(reading.average)} $_unit • '
                                '${_formatVal(reading.min)} to ${_formatVal(reading.max)}',
                    ),
              ],
            ),
          ],
        ),
        Text(
          switch (kind) {
            VitalKind.heartRate =>
              'BPM is heartbeats per minute. Wearable readings are not '
                  'medical measurements.',
            VitalKind.spo2 =>
              'SpO₂ is the estimated share of haemoglobin carrying oxygen. '
                  'Wrist and finger sensors are affected by movement and fit, '
                  'and are not medical measurements.',
            VitalKind.temperature =>
              'Ambient temperature measured by the DHT22 sensor. Normal '
                  'comfort range is 15–32 °C.',
            VitalKind.humidity =>
              'Relative humidity measured by the DHT22 sensor. Normal '
                  'comfort range is 30–70 %.',
          },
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
            child: EventTile(
              event: event,
              title:
                  '${_heart ? event.heartRate : event.spo2} $_unit at the time',
              subtitle: dateTimeLabel(event.time),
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
