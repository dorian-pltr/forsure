import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';
import '../models/portfolio_history.dart';
import 'sure_time_series_chart.dart';

class PortfolioCurve extends StatelessWidget {
  const PortfolioCurve({
    super.key,
    this.valueLabel,
    required this.points,
    required this.rate,
    required this.currency,
    required this.scale,
    required this.locale,
  });

  final String? valueLabel;
  final List<ReturnPoint> points;
  final bool rate;
  final String currency, locale;
  final int scale;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final verified =
        rate ? points.where((p) => p.rate != null).toList() : points;
    if (verified.isEmpty) {
      return Text(l.returnUnavailable,
          style: Theme.of(context).textTheme.titleMedium);
    }
    final first = verified.first.day;
    final includeOpening = !rate || first.open > 0;
    final format = rate
        ? NumberFormat.decimalPercentPattern(locale: locale, decimalDigits: 2)
        : NumberFormat.simpleCurrency(locale: locale, name: currency);

    return SureTimeSeriesChart(
      label: rate ? l.chartReturn : (valueLabel ?? l.chartMarketValue),
      plotKey: const ValueKey('portfolio-plot'),
      zeroBaseline: rate,
      openingLabel: includeOpening
          ? l.performanceOpening(DateFormat.yMMMd(locale).format(first.date))
          : null,
      formatValue: (value) =>
          '${rate && value > 0 ? '+' : ''}${format.format(value)}',
      summary: rate && verified.length == 1 ? l.performanceOnlyDay : null,
      points: [
        if (includeOpening)
          (
            date: first.date.subtract(const Duration(days: 1)),
            value: rate ? 0.0 : first.open / scale,
          ),
        for (final p in verified)
          (date: p.day.date, value: rate ? p.rate! : p.day.close / scale),
      ],
    );
  }
}
