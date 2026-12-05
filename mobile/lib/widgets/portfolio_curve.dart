import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/portfolio_history.dart';
import '../l10n/app_localizations.dart';

class PortfolioCurve extends StatefulWidget {
  const PortfolioCurve(
      {super.key,
      required this.points,
      required this.rate,
      required this.currency,
      required this.scale,
      required this.locale});
  final List<ReturnPoint> points;
  final bool rate;
  final String currency, locale;
  final int scale;
  @override
  State<PortfolioCurve> createState() => _PortfolioCurveState();
}

class _PortfolioCurveState extends State<PortfolioCurve> {
  DateTime? selectedDay;
  @override
  Widget build(BuildContext context) {
    final points = widget.points, rate = widget.rate, scale = widget.scale;
    final locale = widget.locale, currency = widget.currency;
    if (points.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final blue = dark ? Colors.lightBlueAccent : const Color(0xff2856bd);
    final amber = dark ? Colors.amberAccent : const Color(0xff935900);
    final teal = dark ? Colors.tealAccent : const Color(0xff007568);
    final l = AppLocalizations.of(context);
    final verified =
        rate ? points.where((p) => p.rate != null).toList() : points;
    if (verified.isEmpty) {
      return Text(l.returnUnavailable, style: theme.textTheme.titleMedium);
    }
    final first = verified.first;
    final opening = first.day.open / scale;
    final includeOpening = !rate || first.day.open > 0;
    final primary = <double>[
      if (includeOpening) rate ? 0 : opening,
      for (final p in verified) rate ? p.rate! : p.day.close / scale,
    ];
    final lastCapital = points.lastIndexWhere((p) => p.capital != null);
    final hasCapital = !rate && lastCapital >= 0;
    final secondary = <double?>[
      if (hasCapital) opening,
      if (hasCapital)
        for (final p in points) p.capital == null ? null : p.capital! / scale,
    ];
    final dates = [
      if (includeOpening) first.day.date.subtract(const Duration(days: 1)),
      for (final p in verified) p.day.date,
    ];
    final numbers = [...primary, ...secondary.whereType<double>()];
    if (numbers.isEmpty) return const SizedBox.shrink();
    final low = numbers.reduce(math.min), high = numbers.reduce(math.max);
    final fmt = rate
        ? NumberFormat.decimalPercentPattern(locale: locale, decimalDigits: 2)
        : NumberFormat.simpleCurrency(locale: locale, name: currency);
    final index = dates.indexOf(selectedDay ?? dates.last);
    final active = index < 0 ? dates.length - 1 : index;
    final firstColor = rate ? teal : blue;
    void select(int i) {
      if (dates[i] != selectedDay) setState(() => selectedDay = dates[i]);
    }

    final label = rate ? l.chartReturn : l.chartMarketValue;
    String amount(double value) =>
        (rate && value > 0 ? '+' : '') + fmt.format(value);
    final stamp = DateFormat.yMMMd(locale);
    String dateAt(int i) => includeOpening && i == 0
        ? l.performanceOpening(stamp.format(first.day.date))
        : stamp.format(dates[i]);
    final chartColor =
        rate && primary.last < 0 ? theme.colorScheme.error : firstColor;
    final singleDay = rate && verified.length == 1;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: theme.textTheme.labelLarge),
      Text(amount(primary[active]),
          style: theme.textTheme.headlineMedium?.copyWith(
              color: rate
                  ? (primary[active] < 0 ? theme.colorScheme.error : teal)
                  : null,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()])),
      Text(dateAt(active), style: theme.textTheme.bodySmall),
      if (singleDay) ...[
        const SizedBox(height: 8),
        Text(l.performanceOnlyDay, style: theme.textTheme.bodyMedium),
      ] else ...[
        const SizedBox(height: 14),
        Text(fmt.format(high), style: theme.textTheme.labelSmall),
        LayoutBuilder(builder: (context, box) {
          void inspect(double x) {
            final t = (x / box.maxWidth).clamp(0, 1) *
                dates.last.difference(dates.first).inDays;
            var best = 0;
            for (var i = 1; i < dates.length; i++) {
              if ((dates[i].difference(dates.first).inDays - t).abs() <
                  (dates[best].difference(dates.first).inDays - t).abs()) {
                best = i;
              }
            }
            select(best);
          }

          String spoken(int i) => '${dateAt(i)} · ${amount(primary[i])}';
          return Semantics(
              label: rate ? l.chartReturn : l.chartMarketValue,
              value: spoken(active),
              increasedValue:
                  active + 1 < dates.length ? spoken(active + 1) : null,
              decreasedValue: active > 0 ? spoken(active - 1) : null,
              onIncrease:
                  active + 1 < dates.length ? () => select(active + 1) : null,
              onDecrease: active > 0 ? () => select(active - 1) : null,
              child: MouseRegion(
                  cursor: SystemMouseCursors.precise,
                  onHover: (e) => inspect(e.localPosition.dx),
                  onExit: (_) => setState(() => selectedDay = null),
                  child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      key: const ValueKey('portfolio-plot'),
                      onTapDown: (e) => inspect(e.localPosition.dx),
                      onHorizontalDragUpdate: (e) =>
                          inspect(e.localPosition.dx),
                      child: SizedBox(
                          width: double.infinity,
                          height: 160,
                          child: CustomPaint(
                              painter: _Lines(
                                  primary,
                                  secondary,
                                  dates,
                                  low,
                                  high,
                                  chartColor,
                                  amber,
                                  active,
                                  theme.dividerColor))))));
        }),
        Text(fmt.format(low), style: theme.textTheme.labelSmall),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(DateFormat.MMMd(locale).format(first.day.date),
              style: theme.textTheme.labelSmall),
          Text(DateFormat.MMMd(locale).format(dates.last),
              style: theme.textTheme.labelSmall)
        ])
      ],
      if (hasCapital) ...[
        const SizedBox(height: 10),
        Row(children: [
          Icon(Icons.horizontal_rule, size: 18, color: amber),
          const SizedBox(width: 6),
          Expanded(
              child: Text(l.performanceReference,
                  style: theme.textTheme.bodySmall)),
          Text(fmt.format(secondary[active] ?? secondary[lastCapital + 1]!),
              style: theme.textTheme.labelMedium),
        ]),
        if (secondary[active] == null)
          Text(
              l.performanceCapitalAsOf(
                  stamp.format(points[lastCapital].day.date)),
              style: theme.textTheme.bodySmall),
      ],
    ]);
  }
}

class _Lines extends CustomPainter {
  _Lines(this.main, this.capital, this.dates, this.low, this.high, this.first,
      this.second, this.active, this.grid);
  final List<double?> main, capital;
  final List<DateTime> dates;
  final double low, high;
  final Color first, second, grid;
  final int active;
  @override
  void paint(Canvas canvas, Size size) {
    final days = math.max(1, dates.last.difference(dates.first).inDays);
    for (final fraction in [0.0, 0.5, 1.0]) {
      final y = (size.height - 4) * fraction + 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y),
          Paint()..color = grid.withValues(alpha: .28));
    }
    final markerX =
        size.width * dates[active].difference(dates.first).inDays / days;
    canvas.drawLine(Offset(markerX, 0), Offset(markerX, size.height),
        Paint()..color = grid);
    void line(List<double?> values, Color color, {bool fill = false}) {
      final stroke = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..strokeWidth = fill ? 2.6 : 1.6;
      final gradient = Paint()
        ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              color.withValues(alpha: .18),
              color.withValues(alpha: 0)
            ]).createShader(Offset.zero & size);
      final segment = <Offset>[];
      Offset? marker;
      void drawSegment() {
        if (segment.isEmpty) return;
        final path = Path()..moveTo(segment.first.dx, segment.first.dy);
        for (var j = 1; j < segment.length; j++) {
          if (!fill) path.lineTo(segment[j].dx, segment[j - 1].dy);
          path.lineTo(segment[j].dx, segment[j].dy);
        }
        if (fill && segment.length > 1) {
          final area = Path.from(path)
            ..lineTo(segment.last.dx, size.height)
            ..lineTo(segment.first.dx, size.height)
            ..close();
          canvas.drawPath(area, gradient);
        }
        canvas.drawPath(path, stroke);
        if (segment.length == 1) {
          canvas.drawCircle(segment.first, 2, Paint()..color = color);
        }
        segment.clear();
      }

      for (var i = 0; i < values.length; i++) {
        final n = values[i];
        if (n == null ||
            (i > 0 && dates[i].difference(dates[i - 1]).inDays != 1)) {
          drawSegment();
        }
        if (n == null) continue;
        final x = size.width * dates[i].difference(dates.first).inDays / days;
        final y = high == low
            ? size.height / 2
            : (high - n) / (high - low) * (size.height - 8) + 4;
        final point = Offset(x, y);
        segment.add(point);
        if (i == active) marker = point;
      }
      drawSegment();
      if (marker != null) {
        canvas.drawCircle(
            marker, 7, Paint()..color = color.withValues(alpha: .15));
        canvas.drawCircle(marker, 3.8, Paint()..color = color);
      }
    }

    line(capital, second);
    line(main, first, fill: true);
  }

  @override
  bool shouldRepaint(_Lines old) => true;
}
