import 'package:flutter/material.dart';

import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';

/// Inline time range controls shared by portfolio and security charts.
class SureChartPeriods<T> extends StatelessWidget {
  const SureChartPeriods({
    super.key,
    required this.periods,
    required this.selected,
    required this.onChanged,
    required this.calendar,
    this.fullLabels,
  });

  final Map<T, String> periods;
  final T? selected;
  final ValueChanged<T> onChanged;
  final Widget calendar;
  final Map<T, String>? fullLabels;

  @override
  Widget build(BuildContext context) {
    final palette = SureColors.of(context).palette;
    final style = Theme.of(context).textTheme.labelMedium;
    final direction = Directionality.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    const radius = BorderRadius.all(Radius.circular(SureTokens.radiusMd));

    Widget period(T value, String label) {
      final active = selected == value;
      final fullLabel = fullLabels?[value];
      final button = Semantics(
        button: true,
        selected: active,
        child: InkWell(
          onTap: () => onChanged(value),
          borderRadius: radius,
          child: SizedBox(
            height: 44,
            child: Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: active ? palette.surfaceInset : Colors.transparent,
                  borderRadius: radius,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: SureSpacing.xs,
                    vertical: SureSpacing.xs,
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    style: style?.copyWith(
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color:
                          active ? palette.textPrimary : palette.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      return fullLabel == null
          ? button
          : Tooltip(message: fullLabel, child: button);
    }

    return Padding(
      padding: const EdgeInsets.only(top: SureSpacing.sm),
      child: Row(
        children: [
          Expanded(
            child: LayoutBuilder(builder: (context, constraints) {
              final cellWidth = constraints.maxWidth / periods.length;
              final fits = periods.values.every((label) {
                final painter = TextPainter(
                  text: TextSpan(
                    text: label,
                    style: style?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  maxLines: 1,
                  textScaler: scaler,
                  textDirection: direction,
                )..layout();
                final width = painter.width;
                painter.dispose();
                return width + 2 * SureSpacing.xs <= cellWidth;
              });
              if (fits) {
                return Row(children: [
                  for (final entry in periods.entries)
                    Expanded(child: period(entry.key, entry.value)),
                ]);
              }
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final entry in periods.entries)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: SureSpacing.xs),
                      child: period(entry.key, entry.value),
                    ),
                ]),
              );
            }),
          ),
          SizedBox(
            width: 44,
            height: 44,
            child: calendar,
          ),
        ],
      ),
    );
  }
}
