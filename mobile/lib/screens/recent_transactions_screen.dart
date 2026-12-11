import '../widgets/sure_filter.dart';
import '../widgets/sure_refresh_scroll_view.dart';
import 'dart:async';
import '../widgets/sure_status.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/transaction.dart';
import '../models/offline_transaction.dart';
import 'transaction_edit_screen.dart';
import '../models/account.dart';
import '../services/cache_repository.dart';
import '../services/portfolio_reader.dart';
import 'package:http/http.dart' as http;
import '../providers/transactions_provider.dart';
import '../providers/accounts_provider.dart';
import '../providers/auth_provider.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';
import '../providers/privacy_provider.dart';
import '../widgets/money_text.dart';
import '../widgets/sure_app_bar_title.dart';
import '../widgets/sure_list_group.dart';
import '../widgets/transaction_list_rows.dart';
import '../l10n/app_localizations.dart';

class RecentTransactionsScreen extends StatefulWidget {
  const RecentTransactionsScreen({super.key, this.appBarActions = const []});

  final List<Widget> appBarActions;

  @override
  State<RecentTransactionsScreen> createState() =>
      RecentTransactionsScreenState();
}

class RecentTransactionsScreenState extends State<RecentTransactionsScreen> {
  static const _staleAfter = CacheTtls.transactions;
  static const _transferCacheKey = 'activity:confirmed-transfers';
  final _client = http.Client();
  Map<String, JsonRow> _transfers = {};
  DateTime? _lastLoadedAt;
  bool _isRefreshing = false;
  bool _pullRefreshing = false;
  bool _refreshFailed = false;
  bool _sessionUnavailable = false;

  void _onCacheInvalidated(Set<String> tags) {
    if (tags.contains(CacheTags.transactions)) {
      _lastLoadedAt = null;
    }
  }

  @override
  void dispose() {
    CacheRepository.instance.removeInvalidationListener(_onCacheInvalidated);
    _client.close();
    super.dispose();
  }

  Future<void> _loadPairs(String token, List<Transaction> transactions) async {
    final cache = CacheRepository.instance;
    final generation = cache.generation;
    final dates = transactions
        .map((t) => t.date.split('T').first)
        .where((s) => DateTime.tryParse(s) != null)
        .toList()
      ..sort();
    if (dates.isEmpty) return;
    try {
      final rows = await PortfolioReader(_client, token).list('transfers', {
        'status': 'confirmed',
        'start_date': dates.first,
        'end_date': dates.last
      });
      final pairs = <String, JsonRow>{};
      for (final r in rows) {
        if (r['status'] != 'confirmed') continue;
        for (final key in ['outflow_transaction', 'inflow_transaction']) {
          final id = r[key]?['id'];
          if (id is String) pairs[id] = r;
        }
      }
      if (!mounted || cache.generation != generation) return;
      setState(() => _transfers = pairs);
      unawaited(cache.write(
        _transferCacheKey,
        pairs,
        ttl: CacheTtls.transactions,
        tags: const [CacheTags.transactions],
      ));
    } catch (_) {
      // Preserve confirmed pairs when the lookup is temporarily unavailable.
    }
  }

  bool _initialLoading = true;
  bool _uncategorizedOnly = false;
  int _transactionLimit = 20;
  final List<int> _limitOptions = [10, 20, 50, 100];

  @override
  void initState() {
    super.initState();
    CacheRepository.instance.addInvalidationListener(_onCacheInvalidated);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadCachedTransfers();
        _loadAllTransactions();
      }
    });
  }

  Future<void> _loadCachedTransfers() async {
    final snapshot = await CacheRepository.instance.read(
      _transferCacheKey,
      allowExpired: true,
    );
    final rows = snapshot?.payload;
    if (!mounted || _transfers.isNotEmpty || rows is! Map) return;
    setState(() {
      _transfers = {
        for (final entry in rows.entries)
          if (entry.key is String && entry.value is Map)
            entry.key as String: Map<String, dynamic>.from(entry.value as Map),
      };
    });
  }

  Future<void> _loadAllTransactions() async {
    final authProvider = context.read<AuthProvider>();
    final transactionsProvider = context.read<TransactionsProvider>();

    final token = authProvider.getValidAccessToken();
    await transactionsProvider.fetchTransactions(accessToken: null);
    final accessToken = await token;

    if (!mounted) return;
    _sessionUnavailable = accessToken == null && !authProvider.isAuthenticated;
    if (accessToken != null) {
      // Load transactions for all accounts
      await transactionsProvider.fetchTransactions(
        accessToken: accessToken,
        forceSync: true,
      );
      if (mounted) {
        _lastLoadedAt = transactionsProvider.lastDownloadedAt;
        setState(() => _initialLoading = false);
        await _loadPairs(accessToken, transactionsProvider.transactions);
      }
    }
    if (mounted) setState(() => _initialLoading = false);
  }

  Future<void> refreshIfStale({bool force = false}) async {
    if (_isRefreshing) return;
    if (force ||
        _lastLoadedAt == null ||
        DateTime.now().difference(_lastLoadedAt!) > _staleAfter) {
      await _refreshTransactions();
    }
  }

  Future<void> _refreshTransactions({bool fromPull = false}) async {
    if (_isRefreshing) return;
    setState(() {
      _isRefreshing = true;
      _pullRefreshing = fromPull;
      _refreshFailed = false;
    });
    try {
      final authProvider = context.read<AuthProvider>();
      final transactionsProvider = context.read<TransactionsProvider>();

      final accessToken = await authProvider.getValidAccessToken();

      if (!mounted) return;
      setState(() => _sessionUnavailable =
          accessToken == null && !authProvider.isAuthenticated);
      if (accessToken == null) {
        await transactionsProvider.fetchTransactions(accessToken: null);
        if (mounted) _refreshFailed = !_sessionUnavailable;
      } else {
        await transactionsProvider.fetchTransactions(
          accessToken: accessToken,
          forceSync: true,
        );
        if (mounted) {
          _lastLoadedAt = transactionsProvider.lastDownloadedAt;
          await _loadPairs(accessToken, transactionsProvider.transactions);
        }
      }
    } catch (_) {
      if (mounted) _refreshFailed = true;
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshing = false;
          _pullRefreshing = false;
        });
      }
    }
  }

  Account? _getAccount(String accountId) {
    final accountsProvider = context.read<AccountsProvider>();
    try {
      return accountsProvider.accounts.firstWhere(
        (a) => a.id == accountId,
      );
    } catch (e) {
      return null;
    }
  }

  List<Transaction> _getSortedTransactions(List<Transaction> transactions) {
    final sorted = List<Transaction>.from(transactions);
    sorted.sort((a, b) {
      try {
        final dateA = DateTime.parse(a.date);
        final dateB = DateTime.parse(b.date);
        return dateB.compareTo(dateA); // Most recent first
      } catch (e) {
        return 0;
      }
    });
    if (_uncategorizedOnly) return sorted;

    final seen = <String>{};
    return sorted
        .where((t) {
          final pair = _transfers[t.id];
          return pair == null || seen.add(pair['id'] as String);
        })
        .take(_transactionLimit)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final transactionsProvider = context.watch<TransactionsProvider>();
    final hideAmounts = context.watch<PrivacyProvider>().hidden;

    final allTransactions = transactionsProvider.offlineTransactions;
    final inactiveAccounts = {
      for (final account in context.watch<AccountsProvider>().accounts)
        if (account.status != null &&
            !const {'active', 'draft'}.contains(account.status))
          account.id,
    };
    // Match Sure's uncategorized scope. Loan payments and contributions can
    // require categories even when they are part of a confirmed transfer.
    final uncategorized = allTransactions.where((row) {
      final kind = row.kind;
      return row.categoryId?.isNotEmpty != true &&
          row.categoryName?.isNotEmpty != true &&
          row.excluded != true &&
          row.splitParent != true &&
          row.syncStatus != SyncStatus.pendingDelete &&
          !inactiveAccounts.contains(row.accountId) &&
          !const {'funds_movement', 'cc_payment'}.contains(kind) &&
          (kind != null || !_transfers.containsKey(row.id));
    }).toList();
    final recentTransactions = _getSortedTransactions(
      _uncategorizedOnly ? uncategorized : allTransactions,
    );

    final loading =
        _initialLoading || _isRefreshing || transactionsProvider.isLoading;
    final loadFailed = _refreshFailed || transactionsProvider.error != null;
    final showUncategorized = allTransactions.isNotEmpty ||
        (!loading && !loadFailed && !_sessionUnavailable);

    return Scaffold(
      appBar: AppBar(
        title: SureAppBarTitle(
          title: widget.appBarActions.isEmpty
              ? l.recentTransactionsTitle
              : l.navTransactions,
          updatedAt: transactionsProvider.lastDownloadedAt,
          isRefreshing: loading,
          showRefreshSpinner: !_pullRefreshing && recentTransactions.isNotEmpty,
          refreshingLabel: _initialLoading && recentTransactions.isEmpty
              ? l.loadingState
              : null,
          refreshFailed: loadFailed && recentTransactions.isNotEmpty,
          onRetry: _refreshTransactions,
        ),
        centerTitle: widget.appBarActions.isEmpty ? null : false,
        actions: widget.appBarActions,
      ),
      body: SureRefreshScrollView(
        onRefresh: () => _refreshTransactions(fromPull: true),
        slivers: [
          if (!_uncategorizedOnly || showUncategorized)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: SureSpacing.xl),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (showUncategorized)
                      Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: SureFilter<void>(
                            key: const ValueKey(
                                'uncategorized-transactions-filter'),
                            icon: Icons.label_off_outlined,
                            title: l.recentTransactionsUncategorizedCount(
                                uncategorized.length),
                            label: l.recentTransactionsUncategorizedShortCount(
                                uncategorized.length),
                            selected: _uncategorizedOnly,
                            onSelected: (value) =>
                                setState(() => _uncategorizedOnly = value),
                          ),
                        ),
                      ),
                    if (!_uncategorizedOnly)
                      PopupMenuButton<int>(
                        tooltip: l.recentTransactionsDisplayLimit,
                        icon: const Icon(Icons.more_horiz),
                        initialValue: _transactionLimit,
                        itemBuilder: (_) => [
                          for (final limit in _limitOptions)
                            CheckedPopupMenuItem(
                              value: limit,
                              checked: limit == _transactionLimit,
                              child: Text(l.recentTransactionsShowN(limit)),
                            ),
                        ],
                        onSelected: (limit) =>
                            setState(() => _transactionLimit = limit),
                      ),
                  ],
                ),
              ),
            ),
          if (recentTransactions.isNotEmpty)
            _buildGroupedTransactions(
                context, l, recentTransactions, hideAmounts)
          else
            SliverFillRemaining(
              hasScrollBody: false,
              child: loading
                  ? (_pullRefreshing
                      ? const SizedBox.shrink()
                      : const SureLoading())
                  : _sessionUnavailable
                      ? SureStatus(
                          title: l.transactionEditSessionExpired,
                          onRetry: context.read<AuthProvider>().logout,
                          actionLabel: l.sessionReconnect,
                        )
                      : loadFailed
                          ? SureStatus.loadError(onRetry: _refreshTransactions)
                          : SureStatus(
                              icon: Icons.receipt_long_outlined,
                              title: _uncategorizedOnly
                                  ? l.recentTransactionsNoUncategorized
                                  : l.recentTransactionsEmpty,
                              detail: _uncategorizedOnly
                                  ? null
                                  : l.recentTransactionsPullToRefresh,
                            ),
            ),
        ],
      ),
    );
  }

  Widget _buildGroupedTransactions(
    BuildContext context,
    AppLocalizations l,
    List<Transaction> recentTransactions,
    bool hideAmounts,
  ) {
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(
        SureSpacing.xl,
        SureSpacing.md,
        SureSpacing.xl,
        MediaQuery.paddingOf(context).bottom + 96,
      ),
      sliver: TransactionDayGroups(
        transactions: recentTransactions,
        rowBuilder: (context, transaction) {
          final transfer = _transfers[transaction.id];
          return _uncategorizedOnly || transfer == null
              ? _buildTransactionItem(context, transaction, hideAmounts)
              : _buildTransferRow(context, l, transfer, hideAmounts);
        },
      ),
    );
  }

  Widget _buildTransferRow(
    BuildContext context,
    AppLocalizations l,
    Map<String, dynamic> pair,
    bool hideAmounts,
  ) {
    final palette = SureColors.of(context).palette;
    final out = pair['outflow_transaction'] as Map;
    final into = pair['inflow_transaction'] as Map;
    final l10n = AppLocalizations.of(context);
    String accountName(Map leg) =>
        leg['account']?['name']?.toString() ??
        l10n.recentTransactionsUnknownAccount;
    final stored = context.watch<TransactionsProvider>().offlineTransactions;
    final theme = Theme.of(context).textTheme;
    return ExpansionTile(
      shape: const Border(),
      collapsedShape: const Border(),
      tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: palette.surfaceInset,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(Icons.swap_horiz, size: 18, color: palette.textSecondary),
      ),
      title: Text(
        '${accountName(out)} → ${accountName(into)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.bodyMedium?.copyWith(fontWeight: SureTokens.weightMedium),
      ),
      subtitle: Text(
        l.internalTransfer,
        style: theme.bodySmall?.copyWith(color: palette.textSecondary),
      ),
      trailing: Text(
        hideAmounts ? '•••' : '${pair['amount']}',
        style: SureMoney.tabular(
          theme.titleSmall?.copyWith(fontWeight: SureTokens.weightSemibold),
        ),
      ),
      children: [
        for (final leg in [out, into])
          SureListRow(
            title: leg['name']?.toString() ?? l.internalTransfer,
            subtitle:
                '${transactionDayLabel(context, leg['date']?.toString() ?? '')} · ${accountName(leg)}',
            trailing: Text(hideAmounts ? '•••' : '${leg['amount'] ?? '—'}'),
            onTap: stored.any((t) => t.id != null && t.id == leg['id'])
                ? () => _openTransaction(
                    context, stored.firstWhere((t) => t.id == leg['id']))
                : null,
          ),
      ],
    );
  }

  Future<void> _openTransaction(
          BuildContext context, OfflineTransaction transaction) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => TransactionEditScreen(transaction: transaction),
      ));

  Widget _buildTransactionItem(
      BuildContext context, Transaction transaction, bool hideAmounts) {
    final account = _getAccount(transaction.accountId);
    final accountName = account?.name ??
        AppLocalizations.of(context).recentTransactionsUnknownAccount;
    final notes = transaction.notes;
    final editable = transaction is OfflineTransaction ? transaction : null;
    return TransactionListRow(
      transaction: transaction,
      subtitle: notes == null || notes.isEmpty
          ? accountName
          : '$accountName · $notes',
      hideAmounts: hideAmounts,
      onTap:
          editable == null ? null : () => _openTransaction(context, editable),
    );
  }
}
