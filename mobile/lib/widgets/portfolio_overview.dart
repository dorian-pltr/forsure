import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../l10n/app_localizations.dart';
import '../models/account.dart';
import '../providers/privacy_provider.dart';
import '../services/portfolio_report.dart';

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
      if (key != null)
        ((buckets[key] ??= {})[a.currency] ??= []).add(a.balanceCents);
    }
    final stale = accounts.where((a) =>
        !a.excludeFromReports &&
        [null, 'active', 'draft'].contains(a.status) &&
        a.balanceDate != null &&
        DateTime.now().difference(a.balanceDate!).inDays > 1);
    if (buckets.isEmpty) return const SizedBox.shrink();
    return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(children: [
          for (final a in stale)
            Text(
                '${a.name} · ${l.investmentsSnapshot(DateFormat.yMd(Localizations.localeOf(context).toString()).format(a.balanceDate!))}'),
          for (final b in buckets.entries)
            ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(b.key),
                subtitle: Text(b.value.entries.map((e) {
                  if (hidden) return '•••';
                  if (e.value.contains(null)) return '${e.key} —';
                  final sum = e.value.cast<int>().fold(0, (a, n) => a + n);
                  return NumberFormat.simpleCurrency(
                          name: e.key,
                          locale: Localizations.localeOf(context).toString())
                      .format(sum / minorScale(e.key));
                }).join(' · ')),
                trailing: b.key == l.investmentsTitle
                    ? const Icon(Icons.chevron_right)
                    : null,
                onTap: b.key == l.investmentsTitle ? onInvest : null),
        ]));
  }
}
