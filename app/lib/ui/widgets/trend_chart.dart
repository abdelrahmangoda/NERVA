import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../history/bucket.dart';
import '../../history/history_period.dart';
import '../../theme/app_theme.dart';
import '../format.dart';
import 'line_chart.dart';

const double _labelWidth = 40;
const double _inset = 8;
const double _axisHeight = 18;

/// A line ([value]), a range band ([low] to [high]), or both.
class TrendSeries {
  const TrendSeries(
    this.label,
    this.color, {
    this.value,
    this.low,
    this.high,
  });

  final String label;
  final Color color;
  final double? Function(Bucket data)? value;
  final double? Function(Bucket data)? low;
  final double? Function(Bucket data)? high;

  bool hasData(Bucket data) =>
      value?.call(data) != null || low?.call(data) != null;
}

/// Time-based chart. Tap, drag or hover to read the exact values at a point.
class TrendChart extends StatefulWidget {
  const TrendChart({
    super.key,
    required this.slots,
    required this.start,
    required this.end,
    required this.series,
    required this.ticks,
    required this.unit,
    required this.semanticLabel,
    this.height = 230,
    this.symmetric = false,
    this.minSpan = 10,
    this.floor,
    this.ceiling,
    this.decimals = 0,
    this.maxGap,
  });

  final List<Slot> slots;
  final DateTime start;
  final DateTime end;
  final List<TrendSeries> series;
  final List<AxisTick> ticks;
  final String unit;
  final String semanticLabel;
  final double height;

  /// Zero stays in the middle, for signed values.
  final bool symmetric;
  final double minSpan;
  final double? floor;
  final double? ceiling;
  final int decimals;

  /// Breaks a line between readings further apart than this.
  final Duration? maxGap;

  double fractionOf(DateTime time) {
    final span = end.difference(start).inMicroseconds;
    if (span <= 0) return 0;
    return time.difference(start).inMicroseconds / span;
  }

  bool hasData(Slot slot) {
    final data = slot.data;
    return data != null && series.any((line) => line.hasData(data));
  }

  @override
  State<TrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<TrendChart> {
  /// Start of the selected interval, so live updates keep the same point.
  DateTime? _selected;

  Slot? get _selectedSlot {
    for (final slot in widget.slots) {
      if (slot.start == _selected && widget.hasData(slot)) return slot;
    }
    return null;
  }

  void _select(double dx, double width) {
    final plot = width - _labelWidth - 4;
    if (plot <= 0) return;
    final target = (dx - _labelWidth) / plot;
    Slot? nearest;
    var best = double.infinity;
    for (final slot in widget.slots) {
      if (!widget.hasData(slot)) continue;
      final distance = (widget.fractionOf(slot.middle) - target).abs();
      if (distance < best) {
        best = distance;
        nearest = slot;
      }
    }
    final chosen = nearest?.start;
    if (chosen != null && chosen != _selected) {
      setState(() => _selected = chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final selected = _selectedSlot;
    return Semantics(
      label: widget.semanticLabel,
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return MouseRegion(
              onHover: (event) => _select(event.localPosition.dx, width),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) =>
                    _select(details.localPosition.dx, width),
                onHorizontalDragUpdate: (details) =>
                    _select(details.localPosition.dx, width),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: _TrendPainter(
                            chart: widget,
                            selected: selected,
                            grid: palette.border,
                            baseline: palette.muted,
                          ),
                        ),
                      ),
                    ),
                    if (selected != null)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: Align(
                            alignment: Alignment(
                              (widget.fractionOf(selected.middle) * 2 - 1)
                                  .clamp(-1.0, 1.0),
                              -1,
                            ),
                            child: _Tooltip(chart: widget, slot: selected),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Tooltip extends StatelessWidget {
  const _Tooltip({required this.chart, required this.slot});

  final TrendChart chart;
  final Slot slot;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final data = slot.data!;
    String number(double value) => value.toStringAsFixed(chart.decimals);

    String? describe(TrendSeries series) {
      final value = series.value?.call(data);
      final low = series.low?.call(data);
      final high = series.high?.call(data);
      final range = low == null || high == null
          ? null
          : '${number(low)} to ${number(high)}';
      if (value != null) {
        final suffix = range == null ? '' : ' ($range)';
        return '${series.label}: ${number(value)} ${chart.unit}$suffix';
      }
      return range == null ? null : '${series.label}: $range ${chart.unit}';
    }

    return Container(
      key: const Key('chart-tooltip'),
      constraints: const BoxConstraints(maxWidth: 230),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: palette.cardAlt,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            slotLabel(slot),
            style: TextStyle(color: palette.muted, fontSize: 11),
          ),
          for (final series in chart.series)
            if (describe(series) case final String line)
              Text(
                line,
                style: TextStyle(
                  color: series.color,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
        ],
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.chart,
    required this.selected,
    required this.grid,
    required this.baseline,
  });

  final TrendChart chart;
  final Slot? selected;
  final Color grid;
  final Color baseline;

  (double, double) _bounds() {
    final values = <double>[];
    for (final slot in chart.slots) {
      final data = slot.data;
      if (data == null) continue;
      for (final series in chart.series) {
        for (final read in [series.value, series.low, series.high]) {
          final value = read?.call(data);
          if (value != null) values.add(value);
        }
      }
    }
    if (chart.symmetric) {
      var peak = chart.minSpan;
      for (final value in values) {
        peak = math.max(peak, value.abs());
      }
      final edge = niceCeil(peak);
      return (-edge, edge);
    }
    final floor = chart.floor;
    final ceiling = chart.ceiling;
    if (values.isEmpty) return (floor ?? 0, (floor ?? 0) + chart.minSpan);
    var low = values.reduce(math.min);
    var high = values.reduce(math.max);
    if (high - low < chart.minSpan) {
      final middle = (high + low) / 2;
      low = middle - chart.minSpan / 2;
      high = middle + chart.minSpan / 2;
    }
    low = low.floorToDouble();
    high = high.ceilToDouble();
    if (floor != null && low < floor) low = floor;
    if (ceiling != null && high > ceiling) high = ceiling;
    return (low, high);
  }

  void _text(Canvas canvas, String text, Offset Function(Size size) place) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: baseline, fontSize: 10),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, place(painter.size));
    painter.dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final plot = Rect.fromLTRB(
      _labelWidth,
      _inset,
      size.width - 4,
      size.height - _axisHeight,
    );
    if (plot.width <= 0 || plot.height <= 0) return;
    final (low, high) = _bounds();
    final span = high - low == 0 ? 1.0 : high - low;
    double yOf(double value) =>
        plot.bottom - (value - low) / span * plot.height;
    double xOf(DateTime time) => plot.left + chart.fractionOf(time) * plot.width;

    for (final value in [high, (high + low) / 2, low]) {
      final y = yOf(value);
      final zero = chart.symmetric && value == 0;
      canvas.drawLine(
        Offset(plot.left, y),
        Offset(plot.right, y),
        Paint()
          ..color = zero ? baseline : grid
          ..strokeWidth = zero ? 1.4 : 1,
      );
      _text(
        canvas,
        value == value.roundToDouble()
            ? value.round().toString()
            : value.toStringAsFixed(1),
        (label) => Offset(plot.left - 6 - label.width, y - label.height / 2),
      );
    }
    for (final tick in chart.ticks) {
      final x = xOf(tick.time);
      _text(
        canvas,
        tick.label,
        (label) => Offset(
          (x - label.width / 2).clamp(
            plot.left,
            math.max(plot.left, size.width - label.width),
          ),
          plot.bottom + 4,
        ),
      );
    }

    canvas.save();
    canvas.clipRect(plot.inflate(3));
    for (final series in chart.series) {
      for (final run in _runs(series)) {
        _paintRun(canvas, series, run, xOf, yOf);
      }
    }
    canvas.restore();

    final point = selected;
    if (point == null) return;
    final x = xOf(point.middle);
    canvas.drawLine(
      Offset(x, plot.top),
      Offset(x, plot.bottom),
      Paint()
        ..color = baseline
        ..strokeWidth = 1,
    );
    final data = point.data!;
    for (final series in chart.series) {
      final value = series.value?.call(data);
      if (value == null) continue;
      canvas.drawCircle(
        Offset(x, yOf(value)),
        4,
        Paint()..color = series.color,
      );
    }
  }

  /// Splits the slots into stretches without missing readings.
  List<List<Slot>> _runs(TrendSeries series) {
    final runs = <List<Slot>>[];
    var run = <Slot>[];
    final gap = chart.maxGap;
    for (final slot in chart.slots) {
      final data = slot.data;
      final present = data != null && series.hasData(data);
      final apart =
          gap != null &&
          run.isNotEmpty &&
          slot.start.difference(run.last.start) > gap;
      if ((!present || apart) && run.isNotEmpty) {
        runs.add(run);
        run = <Slot>[];
      }
      if (present) run.add(slot);
    }
    if (run.isNotEmpty) runs.add(run);
    return runs;
  }

  void _paintRun(
    Canvas canvas,
    TrendSeries series,
    List<Slot> run,
    double Function(DateTime) xOf,
    double Function(double) yOf,
  ) {
    final stroke = Paint()
      ..color = series.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    List<Offset> points(double? Function(Bucket)? read) => [
      for (final slot in run)
        if (read?.call(slot.data!) case final double value)
          Offset(xOf(slot.middle), yOf(value)),
    ];

    void line(List<Offset> path, Paint paint) {
      if (path.length == 1) {
        // An isolated reading would otherwise be invisible.
        canvas.drawCircle(path.first, 2.4, Paint()..color = paint.color);
      } else if (path.length > 1) {
        canvas.drawPath(Path()..addPolygon(path, false), paint);
      }
    }

    final upper = points(series.high);
    final lower = points(series.low);
    if (upper.isNotEmpty && lower.isNotEmpty) {
      if (upper.length == 1) {
        canvas.drawLine(upper.first, lower.first, stroke);
      } else {
        canvas.drawPath(
          Path()..addPolygon([...upper, ...lower.reversed], true),
          Paint()..color = series.color.withValues(alpha: 0.16),
        );
      }
      // Without a centre line, outline the band.
      if (series.value == null) {
        line(upper, stroke..strokeWidth = 1.4);
        line(lower, stroke);
      }
    }
    line(points(series.value), stroke..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(_TrendPainter oldDelegate) => true;
}
