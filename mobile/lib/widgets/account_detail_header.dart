import 'dart:async';

import 'sure_status.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/account.dart';
import '../models/account_balance.dart';
import '../models/account_holding.dart';
import '../providers/auth_provider.dart';
import '../providers/privacy_provider.dart';
import '../services/account_detail_service.dart';
import '../services/cache_repository.dart';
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
  final CacheRepository? cache;

  const AccountDetailHeader({
    super.key,
    required this.account,
    this.accountDetailService,
    this.cache,
  });

  @override
  State<AccountDetailHeader> createState() => _AccountDetailHeaderState();
}

class _AccountDetailHeaderState extends State<AccountDetailHeader> {
  late final AccountDetailService _accountDetailService =
      widget.accountDetailService ?? AccountDetailService();
  late final bool _ownsAccountDetailService =
      widget.accountDetailService == null;
  late final _cache = widget.cache ?? CacheRepository.instance;
  late Account _account;
  int _revision = 0;
  bool _hasDetails = false;
  String get _cacheKey => 'accounts:detail:${widget.account.id}';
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

  @override
  void didUpdateWidget(covariant AccountDetailHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.account.id != widget.account.id ||
        oldWidget.account.currency != widget.account.currency) {
      _account = widget.account;
      _balances = [];
      _holdings = [];
      _weekEnd = null;
      _hasDetails = false;
      _loadDetails();
    }
  }

  Future<void> _loadDetails({bool forceRefresh = false}) async {
    if (_disposed) return;
    final revision = ++_revision;
    final generation = _cache.generation;
    bool isCurrent() =>
        mounted && revision == _revision && generation == _cache.generation;
    final key = _cacheKey;
    final accountId = widget.account.id;
    final auth = context.read<AuthProvider>();
    final now = DateTime.now();
    final end = DateTime.utc(now.year, now.month, now.day);
    _activeDetailLoads++;
    setState(() {
      _isLoading = true;
      _detailsUnavailable = false;
    });

    try {
      if (!_hasDetails) {
        final snapshot = await _cache.read(key, allowExpired: true);
        if (!isCurrent()) return;
        final data = snapshot?.payload;
        if (snapshot != null && data is Map) {
          try {
            final account = Account.fromJson(Map<String, dynamic>.from(data['account'] as Map));
            final balances = (data['balances'] as List)
                .map((row) => AccountBalance.fromJson(Map<String, dynamic>.from(row as Map)))
                .toList();
            final holdings = (data['holdings'] as List)
                .map((row) => AccountHolding.fromJson(Map<String, dynamic>.from(row as Map)))
                .toList();
            final cachedEnd = DateTime.tryParse('${data['end']}');
            if (account.id == accountId && account.currency == widget.account.currency) {
              setState(() {
                _account = account;
                _weekEnd = cachedEnd;
                _balances = balances;
                _holdings = holdings;
                _hasDetails = true;
              });
              if (!forceRefresh && cachedEnd == end && data['complete'] == true &&
                  snapshot.isFreshAt(now, currentTtl: CacheTtls.accountDetail)) {
                return;
              }
            }
          } catch (_) {
            // Live data can replace an older or incomplete cache entry.
          }
        }
      }

      final token = await auth.getValidAccessToken();
      if (!isCurrent()) return;
      if (token == null) {
        _detailsUnavailable = true;
        return;
      }

      final start = end.subtract(const Duration(days: 6));
      final results = await Future.wait([
        _accountDetailService.getAccountDetail(
          accessToken: token,
          accountId: accountId,
        ),
        _accountDetailService.getBalances(
          accessToken: token,
          accountId: accountId,
          startDate: start.toIso8601String().split('T').first,
          endDate: end.toIso8601String().split('T').first,
        ),
        if (_supportsHoldings(_account))
          _accountDetailService.getHoldings(
            accessToken: token,
            accountId: accountId,
          ),
      ]);
      if (!isCurrent()) return;

      final accountResult = results[0];
      final balancesResult = results[1];
      final holdingsResult = results.length > 2 ? results[2] : null;
      if (results.any((result) => result['error'] == 'unauthorized')) {
        await auth.logout();
        return;
      }

      final resolved = accountResult['account'];
      if (accountResult['success'] == true && resolved is Account && resolved.id == accountId) {
        _account = resolved;
      }
      if (balancesResult['success'] == true) {
        _weekEnd = end;
        _balances = (balancesResult['balances'] as List).cast<AccountBalance>();
      }
      if (holdingsResult?['success'] == true) {
        _holdings = (holdingsResult!['holdings'] as List).cast<AccountHolding>();
      }
      _detailsUnavailable = results.any((result) => result['success'] != true);
      if (results.any((result) => result['success'] == true)) {
        _hasDetails = true;
        unawaited(_cache.write(
          key,
          {
            'account': _account.toJson(),
            'balances': _balances.map((balance) => balance.toJson()).toList(),
            'holdings': _holdings.map((holding) => holding.toJson()).toList(),
            'end': _weekEnd?.toIso8601String(),
            'complete': !_detailsUnavailable,
          },
          ttl: CacheTtls.accountDetail,
          tags: const [CacheTags.accounts, CacheTags.transactions, CacheTags.investments],
        ));
      }
    } catch (_) {
      if (isCurrent()) _detailsUnavailable = true;
    } finally {
      if (isCurrent()) setState(() => _isLoading = false);
      _activeDetailLoads--;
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
    final partialDates = <DateTime, String>{};
    if (!hideAmounts && weekStart != null && weekEnd != null) {
      for (final balance in _balances) {
        final date = balance.date;
        final day = DateTime.utc(date.year, date.month, date.day);
        final amount = balance.balanceCents;
        if (amount != null &&
            balance.currency == currency &&
            !day.isBefore(weekStart) &&
            !day.isAfter(weekEnd)) {
          if (valuesByDay.containsKey(day)) continue;
          valuesByDay[day] = amount / scale;
          if (balance.provisional || balance.carriedForward) {
            partialDates[day] =
                '${DateFormat.yMMMd(l.localeName).format(day)} · ${l.chartEstimate}';
          }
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
                      if (displayBalanceDate(context, _account)
                          case final String date)
                        Text(date, style: theme.bodySmall),
                    ],
                  ),
                ),
                if (_isLoading && !_hasDetails)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: SureSpinner(size: 18),
                  )
                else
                  IconButton(
                    icon: const Icon(Icons.refresh),
                    tooltip: l.accountDetailRefreshTooltip,
                    onPressed: _isLoading ? null : () => _loadDetails(forceRefresh: true),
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
                partialDateLabels: partialDates,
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
                              holding.displayTicker.isNotEmpty
                                  ? holding.displayTicker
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
