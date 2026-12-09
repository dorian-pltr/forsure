import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';
import 'money_text.dart';

/// Displays a monetary gain, a rate, or both. Rates are fractions.
class SureGainBadge extends StatelessWidget {
  const SureGainBadge({
    super.key,
    this.amount,
    this.currency,
    this.percent,
    this.label,
    this.note,
    this.hidden = false,
    this.style,
    this.textAlign = TextAlign.end,
    this.emptyText = '—',
  }) : assert(amount == null || currency != null);

  final double? amount, percent;
  final String? currency, label, note;
  final bool hidden;
  final TextStyle? style;
  final TextAlign textAlign;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final base =
        (style ?? theme.labelMedium)?.copyWith(fontWeight: FontWeight.w600);
    final amount = this.amount;
    final percent = this.percent;
    if (amount == null && percent == null) {
      return Text(emptyText,
          textAlign: textAlign,
          style: SureMoney.style(context,
              trend: MoneyTrend.neutral, base: style ?? theme.labelMedium));
    }

    final locale = AppLocalizations.of(context).localeName;
    final amountTrend = SureMoney.trendForAmount(amount == 0 ? null : amount);
    final percentTrend =
        SureMoney.trendForAmount(percent == 0 ? null : percent);
    final tint = hidden ||
            (amountTrend != MoneyTrend.neutral &&
                percentTrend != MoneyTrend.neutral &&
                amountTrend != percentTrend)
        ? MoneyTrend.neutral
        : amountTrend == MoneyTrend.neutral
            ? percentTrend
            : amountTrend;
    TextSpan signed(double value, NumberFormat format, MoneyTrend trend) =>
        TextSpan(
          text:
              '${value > 0 ? '+' : ''}${format.format(value == 0 ? 0 : value)}',
          style: SureMoney.style(context, trend: trend, base: base),
        );
    final plainStyle =
        SureMoney.style(context, trend: MoneyTrend.neutral, base: base);
    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: SureMoney.color(context, tint).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text.rich(
        TextSpan(
          style: plainStyle,
          children: [
            if (hidden)
              const TextSpan(text: '••••')
            else ...[
              if (label case final String label) TextSpan(text: '$label '),
              if (amount != null)
                signed(
                    amount,
                    NumberFormat.simpleCurrency(locale: locale, name: currency),
                    amountTrend),
              if (amount != null && percent != null)
                const TextSpan(text: ' / '),
              if (percent != null)
                signed(
                    percent,
                    NumberFormat.decimalPercentPattern(
                        locale: locale, decimalDigits: 2),
                    percentTrend),
            ],
          ],
        ),
        textAlign: textAlign,
      ),
    );
    return note == null || hidden
        ? badge
        : Tooltip(message: note, child: badge);
  }
}
