import 'sure_status.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/account.dart';
import '../models/account_balance.dart';
import '../models/account_holding.dart';
import '../providers/auth_provider.dart';
import '../providers/privacy_provider.dart';
import '../services/account_detail_service.dart';
import '../services/portfolio_report.dart' show minorScale;
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../l10n/app_localizations.dart';
import '../utils/money_masker.dart';
import '../utils/finance_display.dart';
import 'money_text.dart';
import 'sure_card.dart';
import 'sure_time_series_chart.dart';

class AccountDetailHeader extends StatefulWidget {
  final Account account;
  final AccountDetailService? accountDetailService;

  const AccountDetailHeader({
    super.key,
    required this.account,
    this.accountDetailService,
  });

  @override
  State<AccountDetailHeader> createState() => _AccountDetailHeaderState();
}

class _AccountDetailHeaderState extends State<AccountDetailHeader> {
  late final AccountDetailService _accountDetailService =
      widget.accountDetailService ?? AccountDetailService();
  late final bool _ownsAccountDetailService =
      widget.accountDetailService == null;
  late Account _account;
  bool _isLoading = false;
  bool _detailsUnavailable = false;
  List<AccountBalance> _balances = [];
  DateTime? _weekEnd;
  List<AccountHolding> _holdings = [];
  bool _disposed = false;
  bool _accountDetailServiceClosed = false;
  int _activeDetailLoads = 0;

  @override
  void initState() {
    super.initState();
    _account = widget.account;
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    if (_disposed) return;

    // NOTE: this runs synchronously from initState(); do not touch inherited
    // widgets (e.g. AppLocalizations.of) here. The failure message is localized
    // at render time in build() via the _detailsUnavailable flag.
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final accessToken = await authProvider.getValidAccessToken();
    if (_disposed) return;

    if (accessToken == null) {
      await authProvider.logout();
      return;
    }

    _activeDetailLoads += 1;

    if (mounted) {
      setState(() {
        _isLoading = true;
        _detailsUnavailable = false;
      });
    }

    try {
      final now = DateTime.now();
      final end = DateTime.utc(now.year, now.month, now.day);
      final start = end.subtract(const Duration(days: 6));
      final results = await Future.wait([
        _accountDetailService.getAccountDetail(
          accessToken: accessToken,
          accountId: widget.account.id,
        ),
        _accountDetailService.getBalances(
          accessToken: accessToken,
          accountId: widget.account.id,
          startDate: start.toIso8601String().split('T').first,
          endDate: end.toIso8601String().split('T').first,
        ),
      ]);

      final accountResult = results[0];
      final balancesResult = results[1];
      final resolvedAccount = accountResult['success'] == true &&
              accountResult['account'] is Account
          ? accountResult['account'] as Account
          : _account;

      Map<String, dynamic>? holdingsResult;
      if (_supportsHoldings(resolvedAccount)) {
        holdingsResult = await _accountDetailService.getHoldings(
          accessToken: accessToken,
          accountId: widget.account.id,
        );
      }

      if (!mounted || _disposed) return;

      if (accountResult['error'] == 'unauthorized' ||
          balancesResult['error'] == 'unauthorized' ||
          holdingsResult?['error'] == 'unauthorized') {
        await authProvider.logout();
        return;
      }

      setState(() {
        if (accountResult['success'] == true &&
            accountResult['account'] is Account) {
          _account = resolvedAccount;
        }
        if (balancesResult['success'] == true) {
          _weekEnd = end;
          _balances = (balancesResult['balances'] as List<dynamic>? ?? [])
              .whereType<AccountBalance>()
              .toList();
        }
        if (holdingsResult?['success'] == true) {
          _holdings = (holdingsResult?['holdings'] as List<dynamic>? ?? [])
              .whereType<AccountHolding>()
              .toList();
        }
        if (accountResult['success'] != true &&
            balancesResult['success'] != true) {
          _detailsUnavailable = true;
        }
        _isLoading = false;
      });
    } finally {
      _activeDetailLoads -= 1;
      _closeOwnedAccountDetailServiceIfIdle();
    }
  }

  bool _supportsHoldings(Account account) {
    return account.accountType == 'investment' ||
        account.accountType == 'crypto';
  }

  @override
  void dispose() {
    _disposed = true;
    _closeOwnedAccountDetailServiceIfIdle();
    super.dispose();
  }

  void _closeOwnedAccountDetailServiceIfIdle() {
    if (_ownsAccountDetailService &&
        _disposed &&
        _activeDetailLoads == 0 &&
        !_accountDetailServiceClosed) {
      _accountDetailService.close();
      _accountDetailServiceClosed = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context).textTheme;
    final hideAmounts = context.watch<PrivacyProvider>().hidden;
    final type = switch ((_account.accountType, _account.subtype)) {
      ('depository', 'savings') => l.accountDetailSavings,
      ('depository', 'checking') => l.accountDetailChecking,
      _ => accountTypeName(context, _account),
    };
    final status = switch (_account.status) {
      'draft' => l.accountDetailDraft,
      'disabled' => l.accountDetailDisabled,
      _ => null,
    };
    final institution = _account.institutionName?.trim();
    final currency = _account.currency;
    final scale = minorScale(currency);
    final weekEnd = _weekEnd;
    final weekStart = weekEnd?.subtract(const Duration(days: 6));
    final valuesByDay = <DateTime, double>{};
    if (!hideAmounts && weekStart != null && weekEnd != null) {
      for (final balance in _balances) {
        final date = balance.date;
        final day = DateTime.utc(date.year, date.month, date.day);
        final amount = balance.balanceCents;
        if (amount != null &&
            balance.currency == currency &&
            !day.isBefore(weekStart) &&
            !day.isAfter(weekEnd)) {
          valuesByDay.putIfAbsent(day, () => amount / scale);
        }
      }
    }
    final dates = valuesByDay.keys.toList()..sort();

    return SureCard(
      padding: EdgeInsets.zero,
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        [
                          type,
                          if (institution != null &&
                              institution.isNotEmpty &&
                              !_account.name
                                  .toLowerCase()
                                  .contains(institution.toLowerCase()))
                            institution,
                          if (status != null) status,
                        ].join(' · '),
                        style: theme.labelLarge?.copyWith(
                          color: palette.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        MoneyMasker.mask(displayBalance(context, _account),
                            hidden: hideAmounts),
                        style: SureMoney.tabular(theme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        )),
                      ),
                    ],
                  ),
                ),
                if (_isLoading)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: SureSpinner(size: 18),
                  )
                else
                  IconButton(
                    icon: const Icon(Icons.refresh),
                    tooltip: l.accountDetailRefreshTooltip,
                    onPressed: _loadDetails,
                  ),
              ],
            ),
            if (_supportsHoldings(_account) &&
                (_account.cashBalanceCents != null ||
                    _account.cashBalance != null)) ...[
              const SizedBox(height: SureSpacing.xs),
              Text(
                l.accountDetailCashChip(displayMinorMoney(
                  context,
                  _account.cashBalanceCents,
                  currency,
                  _account.cashBalance,
                  hidden: hideAmounts,
                )),
                style: theme.bodySmall?.copyWith(color: palette.textSecondary),
              ),
            ],
            if (dates.isNotEmpty) ...[
              const SizedBox(height: SureSpacing.lg),
              SureTimeSeriesChart(
                label: l.accountDetailRecentBalanceHistory,
                plotKey: const ValueKey('account-balance-plot'),
                compact: true,
                start: weekStart,
                end: weekEnd,
                formatValue: (value) => displayMoney(context, value, currency),
                points: [
                  for (final date in dates)
                    (date: date, value: valuesByDay[date]!),
                ],
              ),
            ],
            if (_holdings.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                l.accountDetailTopHoldings,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              ..._holdings.take(3).map(
                    (holding) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              holding.ticker?.isNotEmpty == true
                                  ? holding.ticker!
                                  : holding.securityName?.trim().isNotEmpty ==
                                          true
                                      ? holding.securityName!
                                      : l.accountDetailHoldingFallback,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            MoneyMasker.mask(holding.amount,
                                hidden: hideAmounts),
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
            if (_detailsUnavailable) ...[
              const SizedBox(height: 8),
              Text(
                l.accountDetailUnavailable,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.error,
                    ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
