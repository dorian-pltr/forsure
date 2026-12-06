import 'package:flutter/material.dart';

import '../theme/sure_colors.dart';
import 'money_text.dart';
import 'sure_skeleton.dart';

/// Reusable gain/loss display widget used across Investments (position rows,
/// wallet cards, detail sheets, performance summary, and annual returns).
///
/// Colors positive values green and negative values red using Sure's semantic
/// money tokens ([SureMoney]), coloring amount and percentage independently so
/// mixed-sign pairs (e.g. `-27,68 € · +8,07 %`) stay accurate and readable.
class SureReturnText extends StatelessWidget {
  const SureReturnText({
    super.key,
    this.amount,
    this.amountText,
    this.percent,
    this.percentText,
    this.prefix,
    this.hidden = false,
    this.style,
    this.textAlign = TextAlign.end,
    this.pill = false,
    this.isLoading = false,
    this.skeletonWidth = 96,
    this.emptyText = '—',
  });

  final double? amount;
  final String? amountText;
  final double? percent;
  final String? percentText;
  final String? prefix;
  final bool hidden;
  final TextStyle? style;
  final TextAlign textAlign;
  final bool pill;
  final bool isLoading;
  final double skeletonWidth;
  final String emptyText;

  MoneyTrend _trend(double? value) {
    if (hidden || value == null || value == 0) return MoneyTrend.neutral;
    return SureMoney.trendForAmount(value);
  }

  @override
  Widget build(BuildContext context) {
    final palette = SureColors.of(context).palette;
    final baseStyle = style ?? Theme.of(context).textTheme.labelMedium;
    if (isLoading) {
      final height = (baseStyle?.fontSize ?? 13) + 2;
      final alignment = textAlign == TextAlign.start
          ? AlignmentDirectional.centerStart
          : AlignmentDirectional.centerEnd;
      return Align(
        alignment: alignment,
        widthFactor: 1,
        child: SureSkeleton.box(
          width: skeletonWidth,
          height: pill ? height + 6 : height,
          borderRadius: pill ? 8 : 6,
        ),
      );
    }
    final hasAmount = amountText != null && amountText!.isNotEmpty;
    final hasPercent = percentText != null && percentText!.isNotEmpty;

    if (!hasAmount && !hasPercent) {
      return Text(
        emptyText,
        textAlign: textAlign,
        style: SureMoney.style(
          context,
          trend: MoneyTrend.neutral,
          base: baseStyle,
        ),
      );
    }

    final amountTrend = _trend(amount);
    final percentTrend = _trend(percent);
    final primaryTrend = hasAmount ? amountTrend : percentTrend;

    final amountStyle = SureMoney.style(
      context,
      trend: amountTrend,
      base: baseStyle,
    );
    final percentStyle = SureMoney.style(
      context,
      trend: percentTrend,
      base: baseStyle,
    );
    final neutralStyle = SureMoney.tabular(
      (baseStyle ?? const TextStyle()).copyWith(color: palette.textSecondary),
    );

    final spans = <InlineSpan>[
      if (prefix != null && prefix!.isNotEmpty)
        TextSpan(
          text: prefix,
          style: hasAmount ? amountStyle : percentStyle,
        ),
      if (hasAmount) TextSpan(text: amountText, style: amountStyle),
      if (hasAmount && hasPercent) TextSpan(text: ' · ', style: neutralStyle),
      if (hasPercent) TextSpan(text: percentText, style: percentStyle),
    ];

    final text = Text.rich(
      TextSpan(children: spans),
      textAlign: textAlign,
    );

    if (!pill || primaryTrend == MoneyTrend.neutral) {
      return text;
    }

    final tint = SureMoney.color(context, primaryTrend);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: text,
    );
  }
}
