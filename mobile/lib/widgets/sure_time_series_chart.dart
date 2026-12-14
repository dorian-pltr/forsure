import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import 'money_text.dart';

typedef ChartPoint = ({DateTime date, double value});
typedef ChartHeadline = ({double value, String caption});

/// Daily values with a shared touch, pointer and accessibility interaction.
class SureTimeSeriesChart extends StatefulWidget {
  const SureTimeSeriesChart({
    super.key,
    required this.label,
    required this.points,
    required this.formatValue,
    this.plotKey,
    this.start,
    this.end,
    this.colorBySign = false,
    this.showEstimatedGaps = false,
    this.compact = false,
    this.headerNote,
    this.headerAction,
    this.performanceHeader = false,
    this.change,
    this.summary,
    this.openingLabel,
    this.headline,
    this.hideDefaultDate = false,
    this.partialDateLabels = const {},
    this.lastValueGuide,
    this.valueBuilder,
  }) : assert(points.length > 0);

  final String label;
  final List<ChartPoint> points;
  final String Function(double) formatValue;
  final Key? plotKey;
  final DateTime? start, end;

  /// Use gain and loss colors for signed results. Values use the info color.
  final bool colorBySign;
  final bool showEstimatedGaps;
  final bool compact;
  final String? headerNote;
  final Widget? headerAction;
  final bool performanceHeader;
  final Widget? change;

  /// A short note for a series that represents one observation.
  final String? summary;
  final String? openingLabel;
  final ChartHeadline? headline;

  /// Omits the default last-point date when no point is selected. Use this when
  /// that point is a stale observation but the requested period extends past it.
  final bool hideDefaultDate;

  /// One source for the dashed trace, hollow cursor and spoken qualification.
  /// The visible caption always uses the selected observation's date.
  final Map<DateTime, String> partialDateLabels;
  /// Visual reference only. The last real observation remains the final
  /// selectable point, and the guide never contributes to chart statistics.
  final ({DateTime through, String label})? lastValueGuide;
  final Widget Function(double value)? valueBuilder;

  @override
  State<SureTimeSeriesChart> createState() => _SureTimeSeriesChartState();
}

int _day(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

MoneyTrend _trend(double change) {
  if (change == 0) return MoneyTrend.neutral;
  return SureMoney.trendForAmount(change);
}

class _SureTimeSeriesChartState extends State<SureTimeSeriesChart> {
  DateTime? _selectedDate;

  @override
  Widget build(BuildContext context) {
    final points = widget.points;
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toString();
    final selected = points.indexWhere((point) => point.date == _selectedDate);
    final active = selected < 0 ? points.length - 1 : selected;
    final defaultHeadline = selected < 0 ? widget.headline : null;
    final showDefaultDate = selected >= 0 || !widget.hideDefaultDate;
    final value = defaultHeadline?.value ?? points[active].value;
    final start = widget.start ?? points.first.date;
    final end = widget.end ?? points.last.date;
    final days = math.max(1, _day(end) - _day(start));
    final chartColor = widget.colorBySign
        ? SureMoney.color(context, _trend(value))
        : palette.info;
    final stamp = DateFormat.yMMMd(locale);
    final tick = start.year == end.year ? DateFormat.MMMd(locale) : stamp;
    final valueStyle = SureMoney.tabular(
      (widget.compact ? theme.titleSmall : theme.headlineMedium)?.copyWith(
        fontWeight: FontWeight.w600,
        color: widget.colorBySign ? chartColor : null,
      ),
    );
    final dateStyle = theme.bodySmall?.copyWith(color: palette.textSecondary);
    final title = Text(widget.label, style: theme.labelLarge);
    final valueText = widget.valueBuilder?.call(value) ??
        Text(widget.formatValue(value), style: valueStyle);
    final headerNote = widget.headerNote;
    final header = headerNote == null
        ? title
        : Wrap(
            spacing: SureSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [title, Text(headerNote, style: dateStyle)],
          );
    final low = points.map((point) => point.value).reduce(math.min);
    final high = points.map((point) => point.value).reduce(math.max);

    void select(int? index) {
      final next = index == null ? null : points[index].date;
      if (_selectedDate != next) setState(() => _selectedDate = next);
    }

    String dateAt(int index) => index == 0 && widget.openingLabel != null
        ? widget.openingLabel!
        : stamp.format(points[index].date);
    String spoken(int index) {
      final label = widget.partialDateLabels[points[index].date] ?? dateAt(index);
      final guide = index == points.length - 1 ? widget.lastValueGuide : null;
      return '${guide?.label ?? label} · ${widget.formatValue(points[index].value)}';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.compact)
          OverflowBar(
            spacing: SureSpacing.sm,
            alignment: MainAxisAlignment.spaceBetween,
            children: [
              if (selected >= 0 || points.length == 1) valueText else header,
              Text(dateAt(active), style: dateStyle),
            ],
          )
        else if (widget.performanceHeader)
          Row(children: [
            Expanded(
                child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(label: widget.label, child: valueText),
                if (selected >= 0)
                  Text(dateAt(active), style: dateStyle)
                else if (widget.change case final Widget badge)
                  badge,
              ],
            )),
            if (widget.headerAction case final Widget action) action,
          ])
        else ...[
          header,
          valueText,
          if (showDefaultDate)
            Text(defaultHeadline?.caption ?? dateAt(active), style: dateStyle),
        ],
        if (widget.summary case final String note) ...[
          const SizedBox(height: SureSpacing.sm),
          Text(note, style: theme.bodySmall),
        ] else if (points.length > 1) ...[
          SizedBox(height: widget.compact ? SureSpacing.sm : SureSpacing.lg),
          if (!widget.compact)
            Text(widget.formatValue(high), style: theme.labelSmall),
          LayoutBuilder(builder: (context, box) {
            void inspect(double x, {bool toggle = false}) {
              final day = _day(start) + (x / box.maxWidth).clamp(0, 1) * days;
              var best = 0;
              for (var i = 1; i < points.length; i++) {
                if ((_day(points[i].date) - day).abs() <
                    (_day(points[best].date) - day).abs()) {
                  best = i;
                }
              }
              select(toggle && selected == best ? null : best);
            }

            return Semantics(
              label: headerNote == null
                  ? widget.label
                  : '${widget.label} · $headerNote',
              value: spoken(active),
              increasedValue:
                  active + 1 < points.length ? spoken(active + 1) : null,
              decreasedValue: active > 0 ? spoken(active - 1) : null,
              onIncrease:
                  active + 1 < points.length ? () => select(active + 1) : null,
              onDecrease: active > 0 ? () => select(active - 1) : null,
              child: MouseRegion(
                cursor: SystemMouseCursors.precise,
                onHover: (event) => inspect(event.localPosition.dx),
                onExit: (_) => select(null),
                child: GestureDetector(
                  key: widget.plotKey,
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (event) => inspect(event.localPosition.dx,
                      toggle: widget.headline != null),
                  onHorizontalDragUpdate: (event) =>
                      inspect(event.localPosition.dx),
                  onHorizontalDragEnd: (_) => select(null),
                  onHorizontalDragCancel: () => select(null),
                  child: CustomPaint(
                    painter: _TimeSeriesPainter(
                      points: points,
                      start: _day(start),
                      days: days,
                      low: low,
                      high: high,
                      color: chartColor,
                      active: selected < 0 &&
                              (defaultHeadline != null ||
                                  widget.lastValueGuide != null)
                          ? null
                          : active,
                      grid: palette.borderSecondary,
                      showEstimatedGaps: widget.showEstimatedGaps,
                      partialDates: widget.partialDateLabels.keys.toSet(),
                      guideThrough: widget.lastValueGuide?.through,
                      surface: Theme.of(context).colorScheme.surface,
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      height: widget.compact
                          ? 86
                          : widget.performanceHeader
                              ? 208
                              : 160,
                    ),
                  ),
                ),
              ),
            );
          }),
          if (!widget.compact)
            Text(widget.formatValue(low), style: theme.labelSmall),
          Row(
            children: [
              Expanded(child: Text(tick.format(start), style: dateStyle)),
              const SizedBox(width: SureSpacing.sm),
              Expanded(
                child: Text(tick.format(end),
                    style: dateStyle, textAlign: TextAlign.end),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _TimeSeriesPainter extends CustomPainter {
  _TimeSeriesPainter({
    required this.points,
    required this.start,
    required this.days,
    required this.low,
    required this.high,
    required this.color,
    required this.active,
    required this.grid,
    required this.showEstimatedGaps,
    required this.partialDates,
    required this.guideThrough,
    required this.surface,
  });

  final List<ChartPoint> points;
  final int start, days;
  final int? active;
  final double low, high;
  final Color color, grid;
  final bool showEstimatedGaps;
  final Set<DateTime> partialDates;
  final DateTime? guideThrough;
  final Color surface;

  @override
  void paint(Canvas canvas, Size size) {
    final guide = Paint()..color = grid;
    for (final fraction in [0.0, 0.5, 1.0]) {
      final y = (size.height - 4) * fraction + 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), guide);
    }
    Offset position(ChartPoint point) => Offset(
          size.width * (_day(point.date) - start) / days,
          high == low
              ? size.height / 2
              : (high - point.value) / (high - low) * (size.height - 8) + 4,
        );
    final marker = active == null ? null : position(points[active!]);
    if (marker != null) {
      canvas.drawLine(
          Offset(marker.dx, 0), Offset(marker.dx, size.height), guide);
    }

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.6;
    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [color.withValues(alpha: .18), color.withValues(alpha: 0)],
      ).createShader(Offset.zero & size);

    // Keep the dash phase across short edges on dense (e.g. 1Y) plots.
    var phase = 0.0;
    void dashed(Offset from, Offset to) {
      final distance = (to - from).distance;
      if (distance == 0) return;
      for (var offset = -phase; offset < distance; offset += 10) {
        if (offset + 4 <= 0) continue;
        canvas.drawLine(
          Offset.lerp(from, to, math.max(0.0, offset) / distance)!,
          Offset.lerp(from, to, math.min(offset + 4, distance) / distance)!,
          stroke,
        );
      }
      phase = (phase + distance) % 10;
    }

    void hollow(Offset center, double radius) {
      canvas.drawCircle(center, radius, Paint()..color = surface);
      canvas.drawCircle(center, radius, stroke);
    }

    var segmentStart = 0;
    var connectedBefore = false;
    for (var i = 1; i <= points.length; i++) {
      final hasNext = i < points.length;
      final adjacent =
          hasNext && _day(points[i].date) - _day(points[i - 1].date) == 1;
      final partial = hasNext &&
          (partialDates.contains(points[i - 1].date) ||
              partialDates.contains(points[i].date));
      if (adjacent && !partial) {
        phase = 0;
        continue;
      }
      final connect = hasNext && (adjacent || showEstimatedGaps);

      final first = position(points[segmentStart]);
      if (i - segmentStart == 1) {
        if (!partialDates.contains(points[segmentStart].date)) {
          canvas.drawCircle(first, 2, Paint()..color = color);
        } else if (!connectedBefore && !connect) {
          hollow(first, 2.5);
        }
      } else {
        final path = Path()..moveTo(first.dx, first.dy);
        for (var j = segmentStart + 1; j < i; j++) {
          final point = position(points[j]);
          path.lineTo(point.dx, point.dy);
        }
        final area = Path.from(path)
          ..lineTo(position(points[i - 1]).dx, size.height)
          ..lineTo(first.dx, size.height)
          ..close();
        canvas.drawPath(area, fill);
        canvas.drawPath(path, stroke);
      }
      if (connect) {
        dashed(position(points[i - 1]), position(points[i]));
      } else {
        phase = 0;
      }
      connectedBefore = connect;
      segmentStart = i;
    }
    if (guideThrough case final through?) {
      final from = position(points.last);
      final to = position((date: through, value: points.last.value));
      if (to.dx - from.dx > 6) {
        // Separate the guide from the end of the actual curve.
        phase = 4;
        dashed(from, to);
      } else if (to.dx > from.dx && marker != from) {
        // A short tail on a year-long window cannot fit even one dash.
        hollow(to, 2.5);
      }
    }
    if (marker != null) {
      canvas.drawCircle(
          marker, 7, Paint()..color = color.withValues(alpha: .15));
      if (partialDates.contains(points[active!].date)) {
        hollow(marker, 3.8);
      } else {
        canvas.drawCircle(marker, 3.8, Paint()..color = color);
      }
    }
  }

  @override
  bool shouldRepaint(_TimeSeriesPainter old) =>
      old.active != active ||
      old.start != start ||
      old.days != days ||
      old.low != low ||
      old.high != high ||
      old.color != color ||
      old.grid != grid ||
      old.showEstimatedGaps != showEstimatedGaps ||
      old.guideThrough != guideThrough ||
      old.surface != surface ||
      !setEquals(old.partialDates, partialDates) ||
      !listEquals(old.points, points);
}
