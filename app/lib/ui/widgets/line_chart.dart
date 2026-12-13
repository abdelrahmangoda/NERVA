import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../telemetry/telemetry_history.dart';
import '../../theme/app_theme.dart';

/// One line. Null entries are missing readings and leave a gap.
class ChartSeries {
  const ChartSeries(this.label, this.color, this.values);

  final String label;
  final Color color;
  final List<double?> values;
}

/// Smallest 1, 2, 2.5, 5 or 10 multiple of a power of ten that covers [value].
double niceCeil(double value) {
  if (value <= 0) return 1;
  final magnitude = math
      .pow(10, (math.log(value) / math.ln10).floor())
      .toDouble();
  for (final step in const [1.0, 2.0, 2.5, 5.0, 10.0]) {
    if (value <= step * magnitude) return step * magnitude;
  }
  return 10 * magnitude;
}

/// Lightweight line chart. With a [window] it is a rolling chart: the newest
/// sample sits at the right edge and slides in when it arrives.
class LiveLineChart extends StatefulWidget {
  const LiveLineChart({
    super.key,
    required this.series,
    required this.times,
    required this.height,
    required this.semanticLabel,
    this.window,
    this.symmetric = false,
    this.minSpan = 10,
    this.floor,
    this.ceiling,
  });

  final List<ChartSeries> series;
  final List<DateTime> times;
  final double height;
  final String semanticLabel;

  /// Number of horizontal slots. Null stretches the data to the full width.
  final int? window;

  /// Zero stays in the middle, for signed values such as angular velocity.
  final bool symmetric;

  /// Smallest vertical range, so that noise is not magnified.
  final double minSpan;

  /// Physical limits of the quantity, e.g. 0 and 100 for percentages.
  final double? floor;
  final double? ceiling;

  @override
  State<LiveLineChart> createState() => _LiveLineChartState();
}

class _LiveLineChartState extends State<LiveLineChart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 350),
    value: 1,
  );

  @override
  void didUpdateWidget(LiveLineChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.window == null || widget.times.isEmpty) return;
    if (oldWidget.times.isEmpty || oldWidget.times.last != widget.times.last) {
      _slide.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.semanticLabel,
    child: RepaintBoundary(
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: CustomPaint(
          painter: _LineChartPainter(
            chart: widget,
            progress: _slide,
            grid: context.palette.border,
            baseline: context.palette.muted,
            labelColor: context.palette.muted,
          ),
        ),
      ),
    ),
  );
}

class _LineChartPainter extends CustomPainter {
  _LineChartPainter({
    required this.chart,
    required this.progress,
    required this.grid,
    required this.baseline,
    required this.labelColor,
  }) : super(repaint: progress);

  static const double _labelWidth = 40;
  static const double _inset = 7;

  final LiveLineChart chart;
  final Animation<double> progress;
  final Color grid;
  final Color baseline;
  final Color labelColor;

  (double, double) _bounds() {
    final values = [
      for (final series in chart.series) ...series.values.whereType<double>(),
    ];
    if (chart.symmetric) {
      var peak = chart.minSpan;
      for (final value in values) {
        peak = math.max(peak, value.abs());
      }
      final edge = niceCeil(peak);
      return (-edge, edge);
    }
    if (values.isEmpty) return (0.0, chart.minSpan);
    var low = values.reduce(math.min);
    var high = values.reduce(math.max);
    if (high - low < chart.minSpan) {
      final middle = (high + low) / 2;
      low = middle - chart.minSpan / 2;
      high = middle + chart.minSpan / 2;
    }
    low = low.floorToDouble();
    high = high.ceilToDouble();
    final floor = chart.floor;
    final ceiling = chart.ceiling;
    if (floor != null && low < floor) low = floor;
    if (ceiling != null && high > ceiling) high = ceiling;
    return (low, high);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= _labelWidth || size.height <= 2 * _inset) return;
    final (low, high) = _bounds();
    final plot = Rect.fromLTRB(
      _labelWidth,
      _inset,
      size.width - 4,
      size.height - _inset,
    );
    final span = high - low == 0 ? 1.0 : high - low;
    double yOf(double value) =>
        plot.bottom - (value - low) / span * plot.height;

    for (final value in [high, (high + low) / 2, low]) {
      final y = yOf(value);
      final zeroLine = chart.symmetric && value == 0;
      canvas.drawLine(
        Offset(plot.left, y),
        Offset(plot.right, y),
        Paint()
          ..color = zeroLine ? baseline : grid
          ..strokeWidth = zeroLine ? 1.4 : 1,
      );
      final label = TextPainter(
        text: TextSpan(
          text: value == value.roundToDouble()
              ? value.round().toString()
              : value.toStringAsFixed(1),
          style: TextStyle(color: labelColor, fontSize: 10),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: _labelWidth - 4);
      label.paint(
        canvas,
        Offset(_labelWidth - 6 - label.width, y - label.height / 2),
      );
      label.dispose();
    }

    final count = chart.times.length;
    if (count == 0) return;
    final slots = math.max(chart.window ?? count, count);
    final step = slots > 1 ? plot.width / (slots - 1) : 0.0;
    final shift = chart.window == null
        ? 0.0
        : (1 - Curves.easeOut.transform(progress.value)) * step;
    double xOf(int index) => slots > 1
        ? plot.right - (count - 1 - index) * step + shift
        : plot.center.dx;

    canvas.save();
    canvas.clipRect(Rect.fromLTRB(plot.left, 0, size.width, size.height));
    for (final series in chart.series) {
      final line = Paint()
        ..color = series.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final dot = Paint()..color = series.color;
      final path = Path();
      var drawing = false;
      for (var i = 0; i < count && i < series.values.length; i++) {
        final value = series.values[i];
        if (value == null) {
          drawing = false;
          continue;
        }
        final point = Offset(xOf(i), yOf(value));
        final gap =
            i > 0 &&
            chart.times[i].difference(chart.times[i - 1]) > kSampleGap;
        if (drawing && !gap) {
          path.lineTo(point.dx, point.dy);
        } else {
          path.moveTo(point.dx, point.dy);
          // An isolated reading would otherwise be invisible.
          canvas.drawCircle(point, 1.8, dot);
        }
        drawing = true;
        if (i == count - 1) canvas.drawCircle(point, 3, dot);
      }
      canvas.drawPath(path, line);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LineChartPainter oldDelegate) => true;
}
