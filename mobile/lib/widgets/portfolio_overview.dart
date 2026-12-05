import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../l10n/app_localizations.dart';
import '../models/account.dart';
import '../providers/privacy_provider.dart';
import '../services/portfolio_report.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import 'sure_list_group.dart';
import 'sure_icon.dart';

class PortfolioOverview extends StatelessWidget {
  const PortfolioOverview({super.key, required this.accounts, this.onInvest});
  final List<Account> accounts;
  final VoidCallback? onInvest;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context),
        hidden = context.watch<PrivacyProvider>().hidden;
    final buckets = <String, Map<String, List<int?>>>{};
    for (final a in accounts) {
      if (a.excludeFromReports || ![null, 'active', 'draft'].contains(a.status))
        continue;
      final key = switch (a.accountType) {
        'crypto' || 'investment' => l.investmentsTitle,
        'depository' => ['savings', 'cd', 'money_market'].contains(a.subtype)
            ? l.savingsReserve
            : l.liquidAccounts,
        _ => null
      };
      if (key != null) {
        final amount = moneyValue(a.balance);
        ((buckets[key] ??= {})[a.currency] ??= []).add(a.balanceCents ??
            (amount == null
                ? null
                : (amount * minorScale(a.currency)).round()));
      }
    }
    final stale = accounts.where((a) =>
        !a.excludeFromReports &&
        [null, 'active', 'draft'].contains(a.status) &&
        a.balanceDate != null &&
        DateTime.now().difference(a.balanceDate!).inDays > 1);
    if (buckets.isEmpty) return const SizedBox.shrink();
    final palette = SureColors.of(context).palette;
    return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SureListGroup(children: [
            for (final b in buckets.entries)
              SureListRow(
                  leading: Container(
                      padding: const EdgeInsets.all(SureSpacing.md),
                      decoration: BoxDecoration(
                          color: palette.surfaceInset,
                          borderRadius: BorderRadius.circular(8)),
                      child: SureIcon(
                          b.key == l.investmentsTitle
                              ? SureIcons.trendingUp
                              : b.key == l.savingsReserve
                                  ? SureIcons.landmark
                                  : SureIcons.wallet,
                          size: 20,
                          color: palette.textSecondary)),
                  title: b.key,
                  subtitle: b.value.entries.map((e) {
                    if (hidden) return '•••';
                    if (e.value.contains(null)) return '${e.key} —';
                    final sum = e.value.cast<int>().fold(0, (a, n) => a + n);
                    return NumberFormat.simpleCurrency(
                            name: e.key, locale: l.localeName)
                        .format(sum / minorScale(e.key));
                  }).join(' · '),
                  showChevron: b.key == l.investmentsTitle && onInvest != null,
                  onTap: b.key == l.investmentsTitle ? onInvest : null)
          ]),
          for (final a in stale)
            Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                    '${a.name} · ${l.investmentsSnapshot(DateFormat.yMd(l.localeName).format(a.balanceDate!))}',
                    style: Theme.of(context)
                        .textTheme
                        .labelSmall
                        ?.copyWith(color: palette.textSecondary))),
        ]));
  }
}
