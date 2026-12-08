import '../widgets/sure_refresh_scroll_view.dart';
import 'dart:async';
import 'dart:convert';

import '../widgets/sure_status.dart';
import '../widgets/sure_app_bar_title.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/account.dart';
import '../models/transaction.dart';
import '../utils/reportable_transaction.dart';
import '../providers/accounts_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/privacy_provider.dart';
import '../services/budgets_service.dart';
import '../services/cache_repository.dart';
import '../services/transactions_service.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';
import '../utils/money_masker.dart';
import '../widgets/money_text.dart';
import '../widgets/sure_button.dart';

/// Transactions behind one budget line: the category (and, for a parent, its
/// subcategories) within the budget's date range, newest first, paged from
/// `GET /api/v1/transactions` with `category_ids[]`, `start_date` and
/// `end_date`.
class BudgetCategoryTransactionsScreen extends StatefulWidget {
  const BudgetCategoryTransactionsScreen({
    super.key,
    required this.title,
    required this.periodLabel,
    required this.categoryIds,
    required this.startDate,
    required this.endDate,
    this.service,
    this.accessTokenLoader,
  });

  final String title;
  final String periodLabel;
  final List<String> categoryIds;
  final DateTime startDate;
  final DateTime endDate;

  /// Injected for tests.
  final TransactionsService? service;
  final Future<String?> Function()? accessTokenLoader;

  @override
  State<BudgetCategoryTransactionsScreen> createState() =>
      _BudgetCategoryTransactionsScreenState();
}

class _BudgetCategoryTransactionsScreenState
    extends State<BudgetCategoryTransactionsScreen> {
  static const int _perPage = 50;

  late final TransactionsService _service =
      widget.service ?? TransactionsService();
  final List<Transaction> _transactions = [];
  int _page = 0;
  int _totalPages = 1;
  bool _loading = false;
  bool _pullRefreshing = false;
  bool _failed = false;
  final _cache = CacheRepository.instance;
  DateTime? _fetchedAt;

  String get _cacheKey => 'budgets:category:${jsonEncode([
    BudgetsService.formatApiDate(widget.startDate),
    BudgetsService.formatApiDate(widget.endDate),
    widget.categoryIds.toList()..sort(),
  ])}';

  /// Whether the request that failed was a reload from page one, so its retry
  /// repeats it instead of appending the next page to stale rows.
  bool _failedWasReset = false;

  bool get _hasMore => _page < _totalPages;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadPage(reset: true);
    });
  }

  Future<String?> _accessToken() {
    final loader = widget.accessTokenLoader;
    if (loader != null) return loader();
    return context.read<AuthProvider>().getValidAccessToken();
  }

  Future<void> _loadPage({bool reset = false}) async {
    if (_loading) return;
    final generation = _cache.generation;
    final key = _cacheKey;
    bool isCurrent() => mounted && generation == _cache.generation && key == _cacheKey;
    setState(() {
      _loading = true;
      _failed = false;
    });

    final pendingToken = _accessToken();
    if (reset && _page == 0) {
      final snapshot = await _cache.read(key, allowExpired: true);
      if (!isCurrent()) return;
      final data = snapshot?.payload;
      if (data is Map) {
        try {
          final rows = (data['transactions'] as List)
              .map((row) => Transaction.fromJson(Map<String, dynamic>.from(row as Map)))
              .toList();
          final page = data['page'] as int;
          final pages = data['pages'] as int;
          setState(() {
            _transactions.addAll(rows);
            _page = page;
            _totalPages = pages;
            _fetchedAt = snapshot?.fetchedAt;
          });
        } catch (_) {
          // A live request can replace an unreadable snapshot.
        }
      }
    }

    final token = await pendingToken;
    if (!isCurrent()) return;
    if (token == null) {
      setState(() {
        _loading = false;
        _failed = true;
        _failedWasReset = reset;
      });
      return;
    }

    final nextPage = reset ? 1 : _page + 1;
    final result = await _service.getTransactions(
      accessToken: token,
      categoryIds: widget.categoryIds,
      startDate: BudgetsService.formatApiDate(widget.startDate),
      endDate: BudgetsService.formatApiDate(widget.endDate),
      page: nextPage,
      perPage: _perPage,
    );
    if (!isCurrent()) return;

    setState(() {
      _loading = false;
      if (result['success'] == true) {
        if (reset) _transactions.clear();
        _transactions.addAll(
            (result['transactions'] as List<Transaction>).where(countsInCashFlow));
        _page = nextPage;
        final pagination = result['pagination'];
        _totalPages = pagination is Map
            ? (pagination['total_pages'] as num?)?.toInt() ?? nextPage
            : nextPage;
        _fetchedAt = DateTime.now();
      } else {
        _failed = true;
        _failedWasReset = reset;
      }
    });
    if (result['success'] == true) {
      unawaited(_cache.write(
          key,
          {
            'transactions': _transactions.map((row) => row.toJson()).toList(),
            'page': _page,
            'pages': _totalPages,
          },
          ttl: CacheTtls.transactions,
          tags: const [CacheTags.budgets, CacheTags.transactions]));
    }
  }

  Future<void> _pullToRefresh() async {
    if (_loading) return;
    setState(() => _pullRefreshing = true);
    try {
      await _loadPage(reset: true);
    } finally {
      if (mounted) setState(() => _pullRefreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final hideAmounts = context.watch<PrivacyProvider>().hidden;

    final Widget sliver;
    if (_transactions.isEmpty) {
      sliver = SliverFillRemaining(
        hasScrollBody: false,
        child: _pullRefreshing
            ? const SizedBox.shrink()
            : _loading
                ? const SureLoading()
                : _failed
                    ? SureStatus.loadError(
                        onRetry: () => _loadPage(reset: true))
                    : SureStatus(
                        title: l.budgetCategoryTransactionsEmpty(
                            widget.periodLabel),
                        icon: Icons.receipt_long_outlined,
                      ),
      );
    } else {
      sliver = SliverList.separated(
        itemCount: _transactions.length +
            (_hasMore || (_failed && !_failedWasReset) ? 1 : 0),
        separatorBuilder: (_, __) =>
            Divider(height: 1, color: palette.borderSecondary),
        itemBuilder: (context, index) {
          if (index >= _transactions.length) {
            return Padding(
              padding: const EdgeInsets.all(SureSpacing.xl),
              child: Center(
                child: SureButton(
                  label: _failed && !_failedWasReset
                      ? l.commonTryAgain
                      : l.budgetCategoryTransactionsLoadMore,
                  onPressed: _loading || (_failed && _failedWasReset)
                      ? null
                      : _loadPage,
                  loading: _loading && !_pullRefreshing,
                  variant: SureButtonVariant.outline,
                  size: SureButtonSize.sm,
                ),
              ),
            );
          }
          return _TransactionTile(
            transaction: _transactions[index],
            hideAmounts: hideAmounts,
          );
        },
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: SureAppBarTitle(
          title: widget.title,
          contextLabel: widget.periodLabel,
          isRefreshing: _loading || _pullRefreshing,
          showRefreshSpinner: !_pullRefreshing && _transactions.isNotEmpty,
          updatedAt: _fetchedAt,
          refreshFailed: _failed && _failedWasReset && _transactions.isNotEmpty,
          onRetry: () => _loadPage(reset: true),
        ),
      ),
      body: SureRefreshScrollView(onRefresh: _pullToRefresh, slivers: [sliver]),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({
    required this.transaction,
    required this.hideAmounts,
  });

  final Transaction transaction;
  final bool hideAmounts;

  Account? _account(BuildContext context) {
    try {
      final accounts = context.read<AccountsProvider>().accounts;
      for (final account in accounts) {
        if (account.id == transaction.accountId) return account;
      }
    } on ProviderNotFoundException {
      // Account names are optional context; the tile still renders.
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final palette = SureColors.of(context).palette;
    final textTheme = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toString();
    final isIncome = transaction.isIncome;
    final trend = isIncome ? MoneyTrend.inflow : MoneyTrend.outflow;
    final magnitude =
        transaction.amount.replaceFirst(RegExp('^[-\u2212+]'), '');
    final amount = '${isIncome ? '+' : '-'}$magnitude';

    final date = DateTime.tryParse(transaction.date);
    final subtitleParts = <String>[
      if (date != null) DateFormat.yMMMd(locale).format(date),
      if (_account(context)?.name case final String name) name,
      if (transaction.categoryName case final String category) category,
    ];

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: SureSpacing.xl,
        vertical: SureSpacing.xs,
      ),
      title: Text(
        transaction.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textTheme.bodyLarge?.copyWith(
          fontWeight: SureTokens.weightMedium,
        ),
      ),
      subtitle: Text(
        subtitleParts.join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textTheme.bodySmall?.copyWith(color: palette.textSecondary),
      ),
      trailing: MoneyText(
        MoneyMasker.mask(amount, hidden: hideAmounts),
        trend: trend,
        style: textTheme.bodyLarge?.copyWith(
          fontWeight: SureTokens.weightMedium,
        ),
      ),
    );
  }
}
