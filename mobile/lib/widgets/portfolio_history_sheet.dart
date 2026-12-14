import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';
import '../models/portfolio_history.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';

class PortfolioHistorySheet extends StatelessWidget {
  const PortfolioHistorySheet({
    super.key,
    required this.start,
    required this.end,
    required this.plotted,
    required this.partial,
    required this.wallets,
    required this.currency,
    required this.metric,
    required this.includeCash,
    required this.details,
  });

  final DateTime start, end;
  final Set<DateTime> plotted, partial;
  final List<({String name, List<ReturnDay> days})> wallets;
  final String currency, metric;
  final bool includeCash;
  final List<Widget> details;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final text = Theme.of(context).textTheme;
    final date = DateFormat.yMMMd(l.localeName).format;
    final short = DateFormat.MMMd(l.localeName).format;
    final reports = [
      for (final w in wallets)
        for (final source in zeroReports(w.days).entries)
          (name: w.name, origin: source.key, days: source.value),
    ];
    final carried = reports.expand((r) => r.days).toSet();
    final count = end.difference(start).inDays + 1;
    final colors = <Color>[];
    var complete = 0, zeros = 0;
    for (var i = 0; i < count; i++) {
      final day = start.add(Duration(days: i));
      if (!plotted.contains(day) || partial.contains(day)) {
        colors.add(palette.borderSecondary);
      } else if (carried.contains(day)) {
        zeros++;
        colors.add(palette.info.withValues(alpha: .42));
      } else {
        complete++;
        colors.add(palette.info);
      }
    }
    Widget key(Color color, String label) =>
        Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.square_rounded, size: 12, color: color),
          const SizedBox(width: SureSpacing.xs),
          Flexible(child: Text(label, style: text.bodySmall)),
        ]);
    Widget legend(String label, int pieces) => Row(children: [
          SizedBox(
              width: 32,
              child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(
                      pieces,
                      (_) => Container(
                            width: pieces == 1
                                ? 32
                                : pieces == 2
                                    ? 10
                                    : 5,
                            height: 3,
                            color: palette.info,
                          )))),
          const SizedBox(width: SureSpacing.lg),
          Expanded(child: Text(label, style: text.bodySmall)),
        ]);
    return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                  child: Text(l.performanceHistoryDetails,
                      style: text.titleLarge)),
              const CloseButton(),
            ]),
            Text('${date(start)} – ${date(end)} · $currency',
                style: text.bodySmall),
            const SizedBox(height: SureSpacing.xl),
            Text(l.performanceCoverage(plotted.length, count),
                style: text.titleSmall),
            const SizedBox(height: SureSpacing.md),
            if (count > 0)
              ClipRRect(
                  borderRadius: BorderRadius.circular(SureTokens.radiusMd),
                  child: SizedBox(
                      height: 14,
                      width: double.infinity,
                      child: CustomPaint(painter: _CoverageBar(colors)))),
            const SizedBox(height: SureSpacing.md),
            Wrap(
                spacing: SureSpacing.lg,
                runSpacing: SureSpacing.sm,
                children: [
                  if (complete > 0)
                    key(palette.info, l.chartConfirmedDays(complete)),
                  if (zeros > 0)
                    key(palette.info.withValues(alpha: .42),
                        l.chartZeroDays(zeros)),
                  if (count > zeros + complete)
                    key(palette.borderSecondary,
                        l.chartUncertainDays(count - zeros - complete)),
                ]),
            for (final report in reports)
              Container(
                margin: const EdgeInsets.only(top: SureSpacing.lg),
                padding: const EdgeInsets.all(SureSpacing.lg),
                decoration: BoxDecoration(
                    border: Border.all(color: palette.borderSecondary),
                    borderRadius: BorderRadius.circular(SureTokens.radiusLg)),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Expanded(
                            child: Text(report.name, style: text.titleSmall)),
                        Flexible(
                            child: Text(
                                report.days.length == 1
                                    ? date(report.days.first)
                                    : '${short(report.days.first)} – ${date(report.days.last)}',
                                style: text.bodySmall)),
                      ]),
                      const SizedBox(height: SureSpacing.sm),
                      Text(
                          '${l.chartLastRecord(date(report.origin))} · ${NumberFormat.simpleCurrency(locale: l.localeName, name: currency).format(0)}',
                          style: text.bodySmall),
                      const SizedBox(height: SureSpacing.sm),
                      Text(l.chartZeroExplain, style: text.bodySmall),
                    ]),
              ),
            for (final item in details)
              Padding(
                  padding: const EdgeInsets.only(top: SureSpacing.sm),
                  child: item),
            const SizedBox(height: SureSpacing.xl),
            Text(l.chartKey, style: text.titleSmall),
            const SizedBox(height: SureSpacing.md),
            legend(l.chartSolid, 1),
            const SizedBox(height: SureSpacing.sm),
            legend(l.chartDashLabel, 4),
            const SizedBox(height: SureSpacing.sm),
            legend(l.chartGap, 2),
            const Divider(height: 32),
            Text(
                '$metric · ${includeCash ? l.performanceWithCash : l.investmentsWeightBasis}',
                style: text.bodySmall),
          ]),
        ));
  }
}

class _CoverageBar extends CustomPainter {
  const _CoverageBar(this.days);
  final List<Color> days;
  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / days.length;
    final paint = Paint();
    for (var i = 0; i < days.length; i++) {
      canvas.drawRect(
          Rect.fromLTWH(unit * i, 0, unit >= 4 ? unit - 1 : unit, size.height),
          paint..color = days[i]);
    }
  }

  @override
  bool shouldRepaint(_CoverageBar oldDelegate) => oldDelegate.days != days;
}
