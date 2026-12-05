import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/portfolio_history.dart';

class PortfolioCurve extends StatelessWidget {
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
  Widget build(BuildContext context) {
    if (points.isEmpty) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    final opening = points.first.day.open.toDouble() / scale;
    final primary = <double?>[
      rate ? (points.first.day.open > 0 ? 0 : null) : opening,
      for (final p in points) rate ? p.rate : p.day.close / scale
    ];
    final secondary = <double?>[
      if (!rate) opening,
      if (!rate)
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
    final labels = Localizations.localeOf(context).languageCode == 'fr'
        ? (rate ? 'Rendement' : 'Valeur · capital net')
        : (rate ? 'Return' : 'Value · net capital');
    return Semantics(
        label: '$labels · ${fmt.format(low)} – ${fmt.format(high)}',
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(labels, style: Theme.of(context).textTheme.labelMedium),
          Text(fmt.format(high)),
          SizedBox(
              height: 110,
              width: double.infinity,
              child: CustomPaint(
                  painter: _Lines(primary, secondary, dates, low, high,
                      colors.primary, colors.tertiary))),
          Text(fmt.format(low)),
          if (!rate)
            Wrap(spacing: 12, children: [
              Text('━ ${labels.split(' · ').first}',
                  style: TextStyle(color: colors.primary)),
              Text('━ ${labels.split(' · ').last}',
                  style: TextStyle(color: colors.tertiary))
            ]),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(DateFormat.yMd(locale).format(dates.first)),
            Text(DateFormat.yMd(locale).format(dates.last))
          ]),
        ]));
  }
}

class _Lines extends CustomPainter {
  _Lines(this.main, this.capital, this.dates, this.low, this.high, this.first,
      this.second);
  final List<double?> main, capital;
  final List<DateTime> dates;
  final double low, high;
  final Color first, second;
  @override
  void paint(Canvas canvas, Size size) {
    final days = math.max(1, dates.last.difference(dates.first).inDays);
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
