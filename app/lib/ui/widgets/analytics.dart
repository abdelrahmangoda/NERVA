import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../history/bucket.dart';
import '../../history/history_period.dart';
import '../../theme/app_theme.dart';
import '../format.dart';
import 'cards.dart';
import 'detail_scaffold.dart';

/// The selected period and what was recorded in it.
class AnalyticsData {
  const AnalyticsData(this.period, this.slots, this.total, this.window);

  final Period period;
  final List<Slot> slots;
  final Bucket total;

  /// Length of the live view.
  final Duration window;

  bool get live => period.range == HistoryRange.live;

  String get emptyMessage => live
      ? 'No readings in the last ${window.inMinutes} min.'
      : 'No readings recorded for this period.';
}

/// Shared frame of the metric screens: current reading, range selector, period
/// navigation, then the content for the chosen period.
class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({
    super.key,
    required this.title,
    required this.header,
    required this.body,
    this.initialRange = HistoryRange.day,
    this.liveWindow = const Duration(minutes: 5),
  });

  final String title;
  final List<Widget> Function(BuildContext context, AppServices app) header;
  final List<Widget> Function(
    BuildContext context,
    AppServices app,
    AnalyticsData data,
  )
  body;
  final HistoryRange initialRange;
  final Duration liveWindow;

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: title,
    builder: (context, app) => [
      AnalyticsView(
        app: app,
        header: header,
        body: body,
        initialRange: initialRange,
        liveWindow: liveWindow,
      ),
    ],
  );
}

/// The range and period controls with their content, for use inside a page
/// that already scrolls and rebuilds with new data.
class AnalyticsView extends StatefulWidget {
  const AnalyticsView({
    super.key,
    required this.app,
    required this.header,
    required this.body,
    this.initialRange = HistoryRange.day,
    this.liveWindow = const Duration(minutes: 5),
  });

  final AppServices app;
  final List<Widget> Function(BuildContext context, AppServices app) header;
  final List<Widget> Function(
    BuildContext context,
    AppServices app,
    AnalyticsData data,
  )
  body;
  final HistoryRange initialRange;
  final Duration liveWindow;

  @override
  State<AnalyticsView> createState() => _AnalyticsViewState();
}

class _AnalyticsViewState extends State<AnalyticsView> {
  late HistoryRange _range = widget.initialRange;

  /// A date in the period being viewed; null follows the current one.
  DateTime? _anchor;

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    final history = app.monitor.history;
    final now = DateTime.now();
    final period = _range == HistoryRange.live
        ? Period.live(now, widget.liveWindow)
        : Period.containing(_range, _anchor ?? now);
    final slots = buildSlots(history, period);
    final data = AnalyticsData(
      period,
      slots,
      totalOf(slots),
      widget.liveWindow,
    );
    final earliest = history.earliest;

    void show(Period other) => setState(() {
      _anchor = other.contains(DateTime.now()) ? null : other.start;
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...widget.header(context, app),
        kGap,
        RangeSelector(
          selected: _range,
          onChanged: (range) => setState(() => _range = range),
        ),
        if (data.live)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Last ${widget.liveWindow.inMinutes} min',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.palette.muted),
            ),
          )
        else
          PeriodNavigator(
            label: periodLabel(period, now),
            onPrevious: earliest != null && earliest.isBefore(period.start)
                ? () => show(period.previous)
                : null,
            onNext: period.end.isAfter(now) ? null : () => show(period.next),
          ),
        KeyedSubtree(
          // A new range or period starts without a selected point.
          key: ValueKey((_range, data.live ? null : period.start)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: widget.body(context, app, data),
          ),
        ),
      ],
    );
  }
}

class RangeSelector extends StatelessWidget {
  const RangeSelector({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final HistoryRange selected;
  final ValueChanged<HistoryRange> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          for (final range in HistoryRange.values)
            Expanded(
              child: Semantics(
                selected: range == selected,
                button: true,
                child: Material(
                  color: range == selected
                      ? scheme.secondaryContainer
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(11),
                  child: InkWell(
                    key: Key('range-${range.name}'),
                    borderRadius: BorderRadius.circular(11),
                    onTap: () => onChanged(range),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          range.label,
                          style: TextStyle(
                            fontWeight: range == selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: range == selected
                                ? palette.text
                                : palette.muted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class PeriodNavigator extends StatelessWidget {
  const PeriodNavigator({
    super.key,
    required this.label,
    required this.onPrevious,
    required this.onNext,
  });

  final String label;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        IconButton(
          key: const Key('period-previous'),
          tooltip: 'Earlier',
          onPressed: onPrevious,
          icon: const Icon(Icons.chevron_left),
        ),
        Expanded(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        IconButton(
          key: const Key('period-next'),
          tooltip: 'Later',
          onPressed: onNext,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    ),
  );
}

/// The live value and when this quantity was last measured.
class CurrentReading extends StatelessWidget {
  const CurrentReading({
    super.key,
    required this.label,
    required this.value,
    required this.unit,
    required this.color,
    required this.measuredAt,
  });

  final String label;
  final String? value;
  final String unit;
  final Color color;
  final DateTime? measuredAt;

  @override
  Widget build(BuildContext context) {
    final muted = context.palette.muted;
    final time = measuredAt;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: muted)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: value ?? '—',
                    style: TextStyle(
                      fontSize: 44,
                      fontWeight: FontWeight.w800,
                      color: value == null ? muted : color,
                    ),
                  ),
                  TextSpan(
                    text: ' $unit',
                    style: TextStyle(fontSize: 16, color: muted),
                  ),
                ],
              ),
            ),
          ),
          Text(
            time == null
                ? 'No measurement recorded yet'
                : 'Last measured ${dateTimeLabel(time)}',
            style: TextStyle(color: muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// A titled card, used for charts and lists.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [SectionTitle(title), ...children],
      ),
    ),
  );
}

/// Minimum, average and similar figures side by side.
class StatGrid extends StatelessWidget {
  const StatGrid(this.stats, {super.key});

  final List<(String, String)> stats;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: ResponsiveGrid(
      wideColumns: stats.length,
      children: [
        for (final (label, value) in stats)
          AppCard(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(color: context.palette.muted)),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

/// Rows of (time, value), newest first, revealed a page at a time.
class ReadingList extends StatefulWidget {
  const ReadingList({super.key, required this.rows, required this.empty});

  final List<(String, String)> rows;
  final String empty;

  @override
  State<ReadingList> createState() => _ReadingListState();
}

class _ReadingListState extends State<ReadingList> {
  static const int _page = 12;
  int _shown = _page;

  @override
  Widget build(BuildContext context) {
    final muted = context.palette.muted;
    final rows = widget.rows;
    if (rows.isEmpty) {
      return Text(widget.empty, style: TextStyle(color: muted));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (time, value) in rows.take(_shown))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(time, style: TextStyle(color: muted, fontSize: 12)),
                Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        if (rows.length > _shown)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => _shown += _page * 2),
              child: Text('Show more (${rows.length - _shown})'),
            ),
          ),
      ],
    );
  }
}

/// Shown in place of a chart when there is nothing to draw.
class EmptyChart extends StatelessWidget {
  const EmptyChart(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 40),
    child: Column(
      children: [
        Icon(Icons.show_chart, color: context.palette.muted),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(color: context.palette.muted),
        ),
      ],
    ),
  );
}
