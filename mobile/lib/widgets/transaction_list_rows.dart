import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/offline_transaction.dart';
import '../models/transaction.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';
import '../utils/finance_display.dart';
import '../utils/money_masker.dart';
import 'money_text.dart';
import 'sure_list_group.dart';
import 'sync_status_badge.dart';

String transactionDayLabel(BuildContext context, String date) {
  final day = DateTime.tryParse(date);
  final today = DateTime.now();
  final l = AppLocalizations.of(context);
  if (day != null) {
    if (DateUtils.isSameDay(day, today)) return l.performanceRangeToday;
    if (DateUtils.isSameDay(day, DateUtils.addDaysToDate(today, -1))) {
      return l.activityYesterday;
    }
  }
  return displayDate(context, date);
}

class TransactionDayGroups extends StatelessWidget {
  const TransactionDayGroups({
    super.key,
    required this.transactions,
    required this.rowBuilder,
  });

  final List<Transaction> transactions;
  final Widget Function(BuildContext, Transaction) rowBuilder;

  @override
  Widget build(BuildContext context) {
    final byDate = <String, List<Transaction>>{};
    for (final transaction in transactions) {
      (byDate[transaction.date] ??= []).add(transaction);
    }
    final days = byDate.entries.toList();

    return SliverList.builder(
      itemCount: days.length,
      itemBuilder: (context, index) {
        final day = days[index];
        return SureListGroup(
          header: transactionDayLabel(context, day.key),
          margin: const EdgeInsets.only(bottom: SureSpacing.lg),
          children: [
            for (final transaction in day.value)
              rowBuilder(context, transaction),
          ],
        );
      },
    );
  }
}

class TransactionListRow extends StatelessWidget {
  const TransactionListRow({
    super.key,
    required this.transaction,
    required this.subtitle,
    required this.hideAmounts,
    this.onTap,
  });

  final Transaction transaction;
  final String subtitle;
  final bool hideAmounts;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context).textTheme;
    final amount = transactionDisplayAmount(transaction);
    final trend = SureMoney.trendForAmount(amount);
    final color = SureMoney.color(context, trend);
    final signedAmount = amount == null
        ? transaction.amount
        : '${amount < 0 ? '-' : '+'}${displayMoney(context, amount.abs(), transaction.currency)}';
    final syncStatus = switch (transaction) {
      OfflineTransaction(:final syncStatus) => syncStatus,
      _ => SyncStatus.synced,
    };

    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              switch (trend) {
                MoneyTrend.inflow => Icons.arrow_upward,
                MoneyTrend.outflow => Icons.arrow_downward,
                MoneyTrend.neutral => Icons.help_outline,
              },
              size: 18,
              color: color,
            ),
          ),
          const SizedBox(width: SureSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  transaction.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.bodyMedium?.copyWith(
                    fontWeight: SureTokens.weightMedium,
                    color: palette.textPrimary,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        theme.bodySmall?.copyWith(color: palette.textSecondary),
                  ),
                ],
                if (syncStatus != SyncStatus.synced)
                  SyncStatusBadge(syncStatus: syncStatus),
              ],
            ),
          ),
          const SizedBox(width: 10),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * .35,
            ),
            child: MoneyText(
              MoneyMasker.mask(signedAmount, hidden: hideAmounts),
              trend: trend,
              overflow: TextOverflow.ellipsis,
              style: theme.titleSmall?.copyWith(
                fontWeight: SureTokens.weightSemibold,
              ),
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return content;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(onTap: onTap, child: content),
        ),
      ),
    );
  }
}
