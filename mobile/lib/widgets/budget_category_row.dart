import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/budget.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';
import '../utils/finance_display.dart';
import 'budget_progress_bar.dart';
import 'money_text.dart';

/// One budget category line: name, spent-of-budget progress bar and what is
/// left (or how far over). Subcategories render indented under their parent.
class BudgetCategoryRow extends StatelessWidget {
  const BudgetCategoryRow({
    super.key,
    required this.budgetCategory,
    required this.hideAmounts,
    this.onTap,
    this.indented = false,
    this.trailingAction,
    this.sharedAvailableCents,
  });

  final BudgetCategory budgetCategory;
  final bool hideAmounts;
  final VoidCallback? onTap;
  final bool indented;
  final Widget? trailingAction;
  final int? sharedAvailableCents;

  @override
  Widget build(BuildContext context) {
    String money(int? cents, String? fallback) =>
        displayMinorMoney(context, cents, budgetCategory.currency, fallback,
            hidden: hideAmounts);
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final textTheme = Theme.of(context).textTheme;
    final bc = budgetCategory;
    final color = parseCategoryColor(bc.category.color) ?? palette.textSubdued;
    final over = bc.hasDerivedAmounts && bc.isOverBudget;
    final near = bc.isNearLimit;
    final paid = bc.spendingMatchesBills && !bc.inheritsParentBudget &&
        bc.availableToSpendCents == 0;
    final reached = bc.isLimitReached;
    final showProgress =
        bc.hasDerivedAmounts && bc.isBudgeted && !bc.inheritsParentBudget;
    final verticalPadding =
        showProgress && !indented ? SureSpacing.lg : SureSpacing.sm;

    final String trailing;
    Color trailingColor = palette.textSecondary;
    if (!bc.hasDerivedAmounts) {
      trailing = '';
    } else if (bc.isUnallocatedWithSpending) {
      trailing = l.budgetsNoAvailableEnvelope;
      trailingColor = palette.warning;
    } else if (bc.inheritsParentBudget) {
      trailing = l.budgetsSharedBudget;
    } else if (!bc.isBudgeted) {
      trailing = l.budgetsNoLimit;
      if (over) trailingColor = palette.destructive;
    } else if (over) {
      trailing = l.budgetsOverBy(money(bc.availableToSpendCents?.abs(),
          bc.availableToSpend?.replaceFirst(RegExp('^[-−]'), '')));
      trailingColor = palette.destructive;
    } else {
      trailing = l.budgetsAmountLeft(
          money(bc.availableToSpendCents, bc.availableToSpend));
    }

    final spentLine = bc.hasDerivedAmounts
        ? (bc.isBudgeted && !bc.inheritsParentBudget
            ? '${money(bc.actualSpendingCents, bc.actualSpending)} / '
                '${money(bc.displayBudgetedSpendingCents, bc.displayBudgetedSpending)}'
            : money(bc.actualSpendingCents, bc.actualSpending))
        : l.budgetsOfAmount(
            money(bc.displayBudgetedSpendingCents, bc.displayBudgetedSpending));

    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        alignment: AlignmentDirectional.centerStart,
        padding: EdgeInsets.symmetric(
          horizontal: SureSpacing.lg,
          vertical: verticalPadding,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!indented) ...[
              _CategoryAvatar(
                name: bc.name,
                color: color,
                size: 34,
              ),
              const SizedBox(width: SureSpacing.lg),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          bc.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: (indented
                                  ? textTheme.bodyMedium
                                  : textTheme.bodyLarge)
                              ?.copyWith(
                            fontWeight: indented
                                ? SureTokens.weightMedium
                                : SureTokens.weightSemibold,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                      if (over && !bc.isUnallocatedWithSpending)
                        _Badge(
                          label: l.budgetsOverBudget,
                          color: palette.destructive,
                        )
                      else if (near)
                        _Badge(
                          label: l.budgetsNearLimit,
                          color: palette.warning,
                        )
                      else if (reached || paid)
                        _Badge(
                          label: paid ? l.budgetsPaid : l.budgetsLimitReached,
                          color: palette.textSecondary,
                        ),
                      if (trailingAction != null) ...[
                        const SizedBox(width: 4),
                        trailingAction!,
                      ],
                    ],
                  ),
                  if (showProgress) ...[
                    const SizedBox(height: SureSpacing.sm),
                    BudgetProgressBar(
                      fraction: bc.spentFraction,
                      color: color,
                      trackColor: indented ? palette.borderSecondary : null,
                      overBudget: over,
                      nearLimit: near,
                      hidden: hideAmounts,
                    ),
                  ],
                  SizedBox(
                      height: showProgress ? SureSpacing.sm : SureSpacing.xs),
                  OverflowBar(
                    alignment: MainAxisAlignment.spaceBetween,
                    spacing: SureSpacing.md,
                    overflowSpacing: SureSpacing.xs,
                    children: [
                      Text(
                        spentLine,
                        style: SureMoney.tabular(
                          textTheme.bodySmall?.copyWith(
                            color: palette.textSecondary,
                          ),
                        ),
                      ),
                      if (trailing.isNotEmpty)
                        Text(
                          trailing,
                          style: SureMoney.tabular(
                            textTheme.bodySmall?.copyWith(
                              color: trailingColor,
                              fontWeight: over ? SureTokens.weightMedium : null,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (sharedAvailableCents != null) ...[
                    const SizedBox(height: SureSpacing.xs),
                    Text(
                      '${l.budgetsSharedBudget} · ${l.budgetsAmountLeft(money(sharedAvailableCents, null))}',
                      style: textTheme.bodySmall?.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                  if (bc.hasDerivedAmounts &&
                      !bc.inheritsParentBudget &&
                      (bc.rolledOverAmountCents ?? 0) > 0) ...[
                    const SizedBox(height: SureSpacing.xs),
                    Text(
                      l.budgetsRolledOver(
                          money(bc.rolledOverAmountCents, bc.rolledOverAmount)),
                      style: SureMoney.tabular(
                        textTheme.bodySmall?.copyWith(
                          color: palette.textSubdued,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryAvatar extends StatelessWidget {
  const _CategoryAvatar({
    required this.name,
    required this.color,
    required this.size,
  });

  final String name;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    // First user-perceived character, so a name starting with an emoji (a
    // surrogate pair or a ZWJ sequence) isn't cut in half.
    final trimmed = name.trim();
    final initial =
        trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: Text(
        initial,
        style: TextStyle(
          color: color,
          fontWeight: SureTokens.weightSemibold,
          fontSize: size * 0.42,
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsetsDirectional.only(start: SureSpacing.md),
      padding: const EdgeInsets.symmetric(
        horizontal: SureSpacing.sm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(SureTokens.radiusMd),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: SureTokens.weightMedium,
            ),
      ),
    );
  }
}
