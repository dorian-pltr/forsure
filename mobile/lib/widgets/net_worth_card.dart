import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../providers/privacy_provider.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';
import '../utils/money_masker.dart';
import 'money_text.dart';
import 'sure_icon.dart';
import 'sure_filter.dart';

enum AccountFilter { all, assets, liabilities }

class NetWorthCard extends StatelessWidget {
  final Map<String, double> assetTotalsByCurrency;
  final Map<String, double> liabilityTotalsByCurrency;
  final AccountFilter currentFilter;
  final ValueChanged<AccountFilter> onFilterChanged;
  final String Function(String currency, double amount) formatAmount;
  final String? netWorthFormatted;
  final bool isStale;
  final bool isLoading;

  const NetWorthCard({
    super.key,
    required this.assetTotalsByCurrency,
    required this.liabilityTotalsByCurrency,
    required this.currentFilter,
    required this.onFilterChanged,
    required this.formatAmount,
    this.netWorthFormatted,
    this.isStale = false,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = SureColors.of(context).palette;
    final hideAmounts = context.watch<PrivacyProvider>().hidden;
    final maskedNetWorth = netWorthFormatted == null
        ? '--'
        : MoneyMasker.mask(netWorthFormatted!, hidden: hideAmounts);
    String maskedFormat(String currency, double amount) =>
        MoneyMasker.mask(formatAmount(currency, amount), hidden: hideAmounts);

    return Container(
      key: const ValueKey('netWorthCardChrome'),
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        // Align the hero card with the Sure card chrome (mirrors SureCard /
        // AccountCard): tokenized container fill, hairline border, the subtle
        // DS shadow, and the canonical radius — instead of Material's
        // surfaceContainerHighest/outline.
        color: palette.container,
        borderRadius: BorderRadius.circular(SureTokens.radiusLg),
        border: Border.all(color: palette.borderSecondary),
        boxShadow: palette.shadowXs,
      ),
      child: Column(
        children: [
          // Net Worth Section
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Column(
              children: [
                Text(
                  AppLocalizations.of(context).netWorthTitle,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: palette.textSecondary,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  maskedNetWorth,
                  style: SureMoney.tabular(
                    Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: SureTokens.weightMedium,
                          color: isStale && !isLoading
                              ? palette.textSubdued
                              : palette.textPrimary,
                        ),
                  ),
                ),
              ],
            ),
          ),

          // Divider
          Divider(
            height: 1,
            color: palette.borderSecondary,
          ),

          // Assets & Liabilities Row
          IntrinsicHeight(
            child: Row(
              children: [
                // Assets
                Expanded(
                  child: _AccountTotalsFilter(
                    label: AppLocalizations.of(context).calendarSegmentAssets,
                    icon: Icons.account_balance_wallet_outlined,
                    totals: assetTotalsByCurrency,
                    isSelected: currentFilter == AccountFilter.assets,
                    onTap: () {
                      if (currentFilter == AccountFilter.assets) {
                        onFilterChanged(AccountFilter.all);
                      } else {
                        onFilterChanged(AccountFilter.assets);
                      }
                    },
                    onLongPress: () => _showCurrencyBreakdown(
                      context,
                      AppLocalizations.of(context).calendarSegmentAssets,
                      assetTotalsByCurrency,
                      palette.success,
                      maskedFormat,
                    ),
                    formatAmount: maskedFormat,
                  ),
                ),

                // Vertical Divider
                VerticalDivider(
                  width: 1,
                  color: palette.borderSecondary,
                ),

                // Liabilities
                Expanded(
                  child: _AccountTotalsFilter(
                    label:
                        AppLocalizations.of(context).calendarSegmentLiabilities,
                    icon: Icons.credit_card_outlined,
                    totals: liabilityTotalsByCurrency,
                    isSelected: currentFilter == AccountFilter.liabilities,
                    onTap: () {
                      if (currentFilter == AccountFilter.liabilities) {
                        onFilterChanged(AccountFilter.all);
                      } else {
                        onFilterChanged(AccountFilter.liabilities);
                      }
                    },
                    onLongPress: () => _showCurrencyBreakdown(
                      context,
                      AppLocalizations.of(context).calendarSegmentLiabilities,
                      liabilityTotalsByCurrency,
                      palette.destructive,
                      maskedFormat,
                    ),
                    formatAmount: maskedFormat,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showCurrencyBreakdown(
    BuildContext context,
    String title,
    Map<String, double> totals,
    Color color,
    String Function(String currency, double amount) formatAmount,
  ) {
    final sortedEntries = totals.entries.toList()
      ..sort((a, b) => b.value.abs().compareTo(a.value.abs()));

    if (sortedEntries.isEmpty) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        final palette = SureColors.of(context).palette;
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Handle bar
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.borderSecondary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),

              // Title with icon
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SureIcon(
                    title == AppLocalizations.of(context).calendarSegmentAssets
                        ? SureIcons.trendingUp
                        : SureIcons.trendingDown,
                    color: color,
                    size: SureIconSize.md,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: SureTokens.weightMedium,
                          color: color,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Currency list (scrollable when many entries)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.5,
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: sortedEntries.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final entry = sortedEntries[index];
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          entry.key,
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: SureTokens.weightMedium,
                                    color: palette.textSecondary,
                                  ),
                        ),
                        Text(
                          formatAmount(entry.key, entry.value),
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: SureTokens.weightMedium,
                                    color: palette.textPrimary,
                                  ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AccountTotalsFilter extends StatelessWidget {
  const _AccountTotalsFilter({
    required this.label,
    required this.icon,
    required this.totals,
    required this.isSelected,
    required this.onTap,
    required this.onLongPress,
    required this.formatAmount,
  });

  final String label;
  final IconData icon;
  final Map<String, double> totals;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final String Function(String currency, double amount) formatAmount;

  @override
  Widget build(BuildContext context) {
    final sorted = totals.entries.toList()
      ..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
    final style = SureMoney.tabular(
      Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: SureTokens.weightMedium,
            color: isSelected
                ? SureColors.of(context).palette.textInverse
                : SureColors.of(context).palette.textPrimary,
          ),
    );
    Widget amount(String value) => Center(
          child: Text(value,
              style: style, maxLines: 1, overflow: TextOverflow.ellipsis),
        );
    return Padding(
      padding: const EdgeInsets.all(SureSpacing.sm),
      child: SureFilter<void>(
        title: label,
        icon: icon,
        selected: isSelected,
        onSelected: (_) => onTap(),
        onLongPress: sorted.isEmpty ? null : onLongPress,
        details: SizedBox(
          height: 36,
          child: switch (sorted.length) {
            0 => amount('--'),
            1 => amount(formatAmount(sorted.first.key, sorted.first.value)),
            _ => NotificationListener<ScrollNotification>(
                onNotification: (_) => true,
                child: ListWheelScrollView.useDelegate(
                  itemExtent: 30,
                  diameterRatio: 1.5,
                  perspective: 0.003,
                  physics: const FixedExtentScrollPhysics(),
                  childDelegate: ListWheelChildBuilderDelegate(
                    childCount: sorted.length,
                    builder: (context, index) {
                      final entry = sorted[index];
                      return amount(formatAmount(entry.key, entry.value));
                    },
                  ),
                ),
              ),
          },
        ),
      ),
    );
  }
}
