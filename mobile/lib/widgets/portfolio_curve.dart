import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';
import '../models/portfolio_history.dart';
import 'sure_time_series_chart.dart';

class PortfolioCurve extends StatelessWidget {
  const PortfolioCurve({
    super.key,
    this.valueLabel,
    this.estimatedRange,
    this.connectEstimatedGaps = true,
    this.headerAction,
    required this.points,
    required this.rate,
    required this.currency,
    required this.scale,
    required this.locale,
  });

  final String? valueLabel;
  final (DateTime?, DateTime)? estimatedRange;
  final bool connectEstimatedGaps;
  final Widget? headerAction;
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
    final openingDate = first.date.subtract(const Duration(days: 1));
    final firstPoint = includeOpening ? openingDate : first.date;
    final lastPoint = verified.last.day.date;
    final requestedStart = estimatedRange?.$1;
    final requestedEnd = estimatedRange?.$2;
    final format = rate
        ? NumberFormat.decimalPercentPattern(locale: locale, decimalDigits: 2)
        : NumberFormat.simpleCurrency(locale: locale, name: currency);

    return SureTimeSeriesChart(
      label: rate ? l.chartReturn : (valueLabel ?? l.chartMarketValue),
      headerNote: estimatedRange == null ? null : l.chartEstimate,
      plotKey: const ValueKey('portfolio-plot'),
      start: requestedStart != null && requestedStart.isBefore(firstPoint)
          ? requestedStart
          : firstPoint,
      end: requestedEnd != null && requestedEnd.isAfter(lastPoint)
          ? requestedEnd
          : lastPoint,
      headerAction: headerAction,
      showEstimatedGaps: estimatedRange != null && connectEstimatedGaps,
      colorBySign: rate,
      openingLabel: includeOpening
          ? l.performanceOpening(DateFormat.yMMMd(locale).format(first.date))
          : null,
      formatValue: (value) =>
          '${rate && value > 0 ? '+' : ''}${format.format(value)}',
      summary: rate && verified.length == 1 && estimatedRange == null
          ? l.performanceOnlyDay
          : null,
      points: [
        if (includeOpening)
          (
            date: openingDate,
            value: rate ? 0.0 : first.open / scale,
          ),
        for (final p in verified)
          (date: p.day.date, value: rate ? p.rate! : p.day.close / scale),
      ],
    );
  }
}
