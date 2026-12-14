import 'package:flutter/material.dart';

import '../../history/bucket.dart';
import '../../history/history_period.dart';
import '../../history/history_repository.dart';
import '../../theme/app_theme.dart';
import '../format.dart';
import '../icons/app_icon.dart';
import '../navigation.dart';
import '../screens/vital_detail_screen.dart';
import 'dash_card.dart';
import 'trend_data.dart';

const double _chartHeight = 92;
const double _left = 26;
const double _right = 8;
const double _top = 16;
const double _bottom = 17;
const double _bubbleWidth = 58;

enum _Menu { year, heartRate, spo2 }

/// The trend card. Heart rate by default; ranges show recorded data only.
class VitalTrends extends StatefulWidget {
  const VitalTrends({super.key, required this.history});

  final HistoryRepository history;

  @override
  State<VitalTrends> createState() => _VitalTrendsState();
}

class _VitalTrendsState extends State<VitalTrends> {
  HistoryRange _range = HistoryRange.live;
  bool _spo2 = false;

  /// Time of the point the user touched.
  DateTime? _selected;

  Metric get _metric => _spo2 ? Metric.spo2 : Metric.heartRate;

  void _show(HistoryRange range) => setState(() {
    _range = range;
    _selected = null;
  });

  void _choose(_Menu item) {
    switch (item) {
      case _Menu.year:
        _show(HistoryRange.year);
      case _Menu.heartRate || _Menu.spo2:
        setState(() {
          _spo2 = item == _Menu.spo2;
          _selected = null;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final night = Theme.of(context).brightness == Brightness.dark;
    final data = trendData(widget.history, _range, _metric, DateTime.now());

    return Container(
      key: const Key('card-trends'),
      padding: const EdgeInsets.fromLTRB(13, 8, 9, 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(kDashRadius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.hero, palette.heroEnd],
        ),
        border: night ? Border.all(color: palette.border) : null,
        boxShadow: [
          BoxShadow(
            color: palette.shadow,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          SizedBox(
            height: 26,
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    key: const Key('trend-open'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => openScreen(
                      context,
                      _spo2
                          ? const VitalDetailScreen.spo2()
                          : const VitalDetailScreen.heartRate(),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        children: [
                          AppIcon(
                            AppGlyph.chartLine,
                            size: 15,
                            color: palette.onHero,
                          ),
                          const SizedBox(width: 9),
                          Text(
                            _spo2 ? 'SpO₂ Trends' : 'Vital Trends',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: palette.onHero,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                _Ranges(selected: _range, onChanged: _show),
                PopupMenuButton<_Menu>(
                  key: const Key('trend-more'),
                  tooltip: 'More ranges and readings',
                  padding: EdgeInsets.zero,
                  onSelected: _choose,
                  itemBuilder: (context) => [
                    const PopupMenuItem(value: _Menu.year, child: Text('Year')),
                    const PopupMenuDivider(),
                    CheckedPopupMenuItem(
                      value: _Menu.heartRate,
                      checked: !_spo2,
                      child: const Text('Heart rate'),
                    ),
                    CheckedPopupMenuItem(
                      value: _Menu.spo2,
                      checked: _spo2,
                      child: const Text('SpO₂'),
                    ),
                  ],
                  child: SizedBox(
                    width: 20,
                    height: 26,
                    child: Center(
                      child: AppIcon(
                        AppGlyph.more,
                        size: 15,
                        color: palette.onHero,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          SizedBox(
            height: _chartHeight,
            child: LayoutBuilder(
              builder: (context, constraints) =>
                  _chart(context, data, constraints.maxWidth),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chart(BuildContext context, TrendData data, double width) {
    final palette = context.palette;
    final (low, high, ticks) = trendAxis(data.recorded, _spo2);
    final start = data.period.start;
    final span = data.period.end.difference(start).inMilliseconds;
    final plotWidth = width - _left - _right;
    const plotHeight = _chartHeight - _top - _bottom;

    Offset place(TrendPoint point) => Offset(
      _left +
          (point.time.difference(start).inMilliseconds / span).clamp(0.0, 1.0) *
              plotWidth,
      _top + (high - point.value) / (high - low) * plotHeight,
    );

    final recorded = data.recorded.toList();
    TrendPoint? marked = recorded.isEmpty ? null : recorded.last;
    final wanted = _selected;
    if (wanted != null && recorded.isNotEmpty) {
      marked = recorded.reduce(
        (a, b) =>
            a.time.difference(wanted).abs() <= b.time.difference(wanted).abs()
            ? a
            : b,
      );
    }

    final labels = _range == HistoryRange.live
        ? [
            for (var i = 0; i < 7; i++)
              (
                i / 6,
                hourLabel(
                  start.add(Duration(milliseconds: span * i ~/ 6)),
                ),
              ),
          ]
        : [
            for (final tick in axisTicks(data.period))
              (
                tick.time.difference(start).inMilliseconds / span,
                tick.label,
              ),
          ];

    void select(Offset position) {
      if (recorded.isEmpty) return;
      final share = ((position.dx - _left) / plotWidth).clamp(0.0, 1.0);
      setState(
        () => _selected = start.add(
          Duration(milliseconds: (span * share).round()),
        ),
      );
    }

    final unit = _spo2 ? '%' : 'bpm';
    final point = marked;
    final text = TextStyle(fontSize: 9, color: palette.onHeroMuted);

    return Semantics(
      label: recorded.isEmpty
          ? 'No readings in this range'
          : '${_spo2 ? 'SpO₂' : 'Heart rate'} chart, latest '
                '${recorded.last.value.round()} $unit',
      child: GestureDetector(
        key: const Key('trend-chart'),
        behavior: HitTestBehavior.opaque,
        onTapDown: (details) => select(details.localPosition),
        onHorizontalDragUpdate: (details) => select(details.localPosition),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _TrendPainter(
                    segments: _segments(data.points, place),
                    marked: point == null ? null : place(point),
                    grid: [
                      for (final value in ticks)
                        _top + (high - value) / (high - low) * plotHeight,
                    ],
                    color: palette.heroAccent,
                    gridColor: palette.onHeroMuted.withValues(alpha: 0.28),
                  ),
                ),
              ),
            ),
            for (final value in ticks)
              Positioned(
                left: 0,
                top: _top + (high - value) / (high - low) * plotHeight - 6,
                child: Text(value.round().toString(), style: text),
              ),
            for (final (share, label) in labels)
              Positioned(
                left: _left + share * plotWidth - 20,
                bottom: 0,
                width: 40,
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                  textAlign: TextAlign.center,
                  style: text,
                ),
              ),
            if (point == null)
              Positioned.fill(
                child: Center(
                  child: Text(
                    'No readings in this range',
                    style: TextStyle(fontSize: 11, color: palette.onHero),
                  ),
                ),
              )
            else
              Positioned(
                key: const Key('trend-bubble'),
                left: (place(point).dx - _bubbleWidth / 2).clamp(
                  _left,
                  width - _bubbleWidth,
                ),
                top: (place(point).dy - 24).clamp(-4.0, _chartHeight - 40),
                width: _bubbleWidth,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  decoration: BoxDecoration(
                    color: palette.navSelected,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      Text(
                        '${point.value.round()} $unit',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: palette.onNavSelected,
                        ),
                      ),
                      if (_selected != null)
                        Text(
                          _range == HistoryRange.live ||
                                  _range == HistoryRange.day
                              ? hourLabel(point.time)
                              : shortDate(point.time),
                          style: TextStyle(
                            fontSize: 8.5,
                            color: palette.onNavSelected,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static List<List<Offset>> _segments(
    List<TrendPoint?> points,
    Offset Function(TrendPoint) place,
  ) {
    final result = <List<Offset>>[];
    var current = <Offset>[];
    for (final point in points) {
      if (point == null) {
        if (current.isNotEmpty) result.add(current);
        current = <Offset>[];
      } else {
        current.add(place(point));
      }
    }
    if (current.isNotEmpty) result.add(current);
    return result;
  }
}

/// Live, Day, Week and Month. Year is in the menu and takes the last place
/// while it is shown.
class _Ranges extends StatelessWidget {
  const _Ranges({required this.selected, required this.onChanged});

  final HistoryRange selected;
  final ValueChanged<HistoryRange> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final line = palette.heroAccent.withValues(alpha: 0.35);
    final ranges = [
      HistoryRange.live,
      HistoryRange.day,
      HistoryRange.week,
      selected == HistoryRange.year ? HistoryRange.year : HistoryRange.month,
    ];
    return Container(
      height: 21,
      width: 176,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: line),
      ),
      child: Row(
        children: [
          for (var i = 0; i < ranges.length; i++) ...[
            if (i > 0 &&
                ranges[i] != selected &&
                ranges[i - 1] != selected)
              Container(width: 1, color: line),
            Expanded(
              child: Semantics(
                button: true,
                selected: ranges[i] == selected,
                child: InkWell(
                  key: Key('trend-${ranges[i].name}'),
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => onChanged(ranges[i]),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: ranges[i] == selected ? palette.navSelected : null,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      ranges[i].label,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: ranges[i] == selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: ranges[i] == selected
                            ? palette.onNavSelected
                            : palette.onHero,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter({
    required this.segments,
    required this.marked,
    required this.grid,
    required this.color,
    required this.gridColor,
  });

  final List<List<Offset>> segments;
  final Offset? marked;
  final List<double> grid;
  final Color color;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = gridColor
      ..strokeWidth = 0.8;
    for (final y in grid) {
      for (var x = _left; x < size.width - _right; x += 7) {
        canvas.drawLine(Offset(x, y), Offset(x + 3.5, y), line);
      }
    }
    final floor = size.height - _bottom;
    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [color.withValues(alpha: 0.32), color.withValues(alpha: 0.02)],
      ).createShader(Rect.fromLTRB(0, _top, size.width, floor));
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;

    for (final points in segments) {
      if (points.length == 1) {
        canvas.drawCircle(points.single, 2, Paint()..color = color);
        continue;
      }
      final path = smoothPath(points);
      final area = Path.from(path)
        ..lineTo(points.last.dx, floor)
        ..lineTo(points.first.dx, floor)
        ..close();
      canvas
        ..drawPath(area, fill)
        ..drawPath(path, stroke);
    }
    final dot = marked;
    if (dot != null) canvas.drawCircle(dot, 4.2, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TrendPainter old) => true;
}

/// A smooth line through [points] that never swings past them (monotone cubic
/// interpolation), so the curve cannot suggest readings that were not taken.
Path smoothPath(List<Offset> points) {
  final count = points.length;
  final slopes = [
    for (var i = 0; i + 1 < count; i++)
      (points[i + 1].dy - points[i].dy) /
          ((points[i + 1].dx - points[i].dx).abs() < 0.001
              ? 0.001
              : points[i + 1].dx - points[i].dx),
  ];
  final tangents = List<double>.filled(count, 0);
  tangents[0] = slopes.first;
  tangents[count - 1] = slopes.last;
  for (var i = 1; i + 1 < count; i++) {
    final a = slopes[i - 1];
    final b = slopes[i];
    // Flat at peaks and troughs; otherwise the harmonic mean.
    tangents[i] = a * b <= 0 ? 0 : 2 * a * b / (a + b);
  }
  final path = Path()..moveTo(points.first.dx, points.first.dy);
  for (var i = 0; i + 1 < count; i++) {
    final from = points[i];
    final to = points[i + 1];
    final third = (to.dx - from.dx) / 3;
    path.cubicTo(
      from.dx + third,
      from.dy + tangents[i] * third,
      to.dx - third,
      to.dy - tangents[i + 1] * third,
      to.dx,
      to.dy,
    );
  }
  return path;
}
