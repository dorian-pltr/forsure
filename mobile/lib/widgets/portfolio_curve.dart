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
    if (rate && points.every((p) => p.rate == null))
      return Text(l.returnUnavailable);
    final opening = points.first.day.open.toDouble() / scale;
    final primary = <double?>[
      rate ? (points.first.day.open > 0 ? 0 : null) : opening,
      for (final p in points) rate ? p.rate : p.day.close / scale
    ];
    final hasCapital = !rate && points.any((p) => p.capital != null);
    final secondary = <double?>[
      if (hasCapital) opening,
      if (hasCapital)
        for (final p in points) p.capital == null ? null : p.capital! / scale
    ];
    final dates = [
      points.first.day.date.subtract(const Duration(days: 1)),
      for (final p in points) p.day.date
    ];
    final numbers = [...primary, ...secondary].whereType<double>().toList();
    if (numbers.isEmpty) return const SizedBox.shrink();
    final low = numbers.reduce(math.min), high = numbers.reduce(math.max);
    final fmt = rate
        ? NumberFormat.decimalPercentPattern(locale: locale, decimalDigits: 1)
        : NumberFormat.simpleCurrency(locale: locale, name: currency);
    final index = dates.indexOf(selectedDay ?? dates.last);
    final active = index < 0 ? dates.length - 1 : index;
    final firstColor = rate ? teal : blue;
    void select(int i) {
      if (dates[i] != selectedDay) setState(() => selectedDay = dates[i]);
    }

    Widget legend(String label, double? value, Color color, IconData icon) =>
        Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 4),
          Flexible(
              child: Text('$label  ${value == null ? "—" : fmt.format(value)}',
                  style: theme.textTheme.labelMedium))
        ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(DateFormat.yMMMd(locale).format(dates[active]),
          style: theme.textTheme.labelMedium),
      Wrap(spacing: 16, runSpacing: 4, children: [
        legend(rate ? l.chartReturn : l.chartMarketValue, primary[active],
            firstColor, Icons.show_chart),
        if (hasCapital)
          legend(l.chartNetCapital, secondary[active], amber,
              Icons.horizontal_rule)
      ]),
      const SizedBox(height: 8),
      Text(fmt.format(high), style: theme.textTheme.labelSmall),
      LayoutBuilder(builder: (context, box) {
        void inspect(double x) {
          final t = (x / box.maxWidth).clamp(0, 1) *
              dates.last.difference(dates.first).inDays;
          var best = 0;
          for (var i = 1; i < dates.length; i++) {
            if ((dates[i].difference(dates.first).inDays - t).abs() <
                (dates[best].difference(dates.first).inDays - t).abs())
              best = i;
          }
          select(best);
        }

        String spoken(int i) =>
            '${DateFormat.yMMMd(locale).format(dates[i])} · ${primary[i] == null ? "—" : fmt.format(primary[i])}';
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
                    onHorizontalDragUpdate: (e) => inspect(e.localPosition.dx),
                    child: SizedBox(
                        width: double.infinity,
                        height: 142,
                        child: CustomPaint(
                            painter: _Lines(
                                primary,
                                secondary,
                                dates,
                                low,
                                high,
                                firstColor,
                                amber,
                                active,
                                theme.dividerColor))))));
      }),
      Text(fmt.format(low), style: theme.textTheme.labelSmall),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(DateFormat.MMMd(locale).format(dates.first),
            style: theme.textTheme.labelSmall),
        Text(DateFormat.MMMd(locale).format(dates.last),
            style: theme.textTheme.labelSmall)
      ])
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
    void line(List<double?> values, Color color) {
      final path = Path();
      var move = true;
      for (var i = 0; i < values.length; i++) {
        final n = values[i];
        if (n == null) {
          move = true;
          continue;
        }
        final x = size.width * dates[i].difference(dates.first).inDays / days;
        final y = high == low
            ? size.height / 2
            : (high - n) / (high - low) * (size.height - 4) + 2;
        if (move || (i > 0 && dates[i].difference(dates[i - 1]).inDays != 1)) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
        if (i == active || move)
          canvas.drawCircle(
              Offset(x, y), i == active ? 4 : 1.8, Paint()..color = color);
        move = false;
      }
      canvas.drawPath(
          path,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
    }

    line(capital, second);
    line(main, first);
  }

  @override
  bool shouldRepaint(_Lines old) => true;
}
