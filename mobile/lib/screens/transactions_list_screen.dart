import '../widgets/sure_app_bar_title.dart';
import '../widgets/sure_refresh_scroll_view.dart';
import '../widgets/sure_status.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/account.dart';
import '../models/transaction.dart';
import '../models/offline_transaction.dart';
import '../providers/auth_provider.dart';
import '../providers/categories_provider.dart';
import '../providers/transaction_splits_provider.dart';
import '../providers/transactions_provider.dart';
import '../screens/transaction_edit_screen.dart';
import '../screens/transaction_form_screen.dart';
import '../services/account_detail_service.dart';
import '../widgets/account_detail_header.dart';
import '../widgets/category_filter.dart';
import '../widgets/sync_status_badge.dart';
import '../services/log_service.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';
import '../providers/privacy_provider.dart';
import '../utils/amount_parser.dart';
import '../utils/finance_display.dart';
import '../utils/money_masker.dart';
import '../utils/split_list_grouping.dart';
import '../widgets/money_text.dart';
import '../widgets/sure_card.dart';
import '../widgets/sure_list_group.dart';
import '../l10n/app_localizations.dart';

class TransactionsListScreen extends StatefulWidget {
  final Account account;
  final AccountDetailService? accountDetailService;

  const TransactionsListScreen({
    super.key,
    required this.account,
    this.accountDetailService,
  });

  @override
  State<TransactionsListScreen> createState() => _TransactionsListScreenState();
}

class _TransactionsListScreenState extends State<TransactionsListScreen> {
  bool _isSelectionMode = false;
  bool _pullRefreshing = false;
  final Set<String> _selectedTransactions = {};
  Set<String> _selectedCategoryIds = {};

  @override
  void initState() {
    super.initState();
    _loadTransactions();
    _loadCategories();
  }

  ({String amount, MoneyTrend trend, IconData icon}) _displayAmount(
    OfflineTransaction transaction,
  ) {
    final raw = transaction.amountDecimal ?? transaction.amount;
    try {
      final parsed = AmountParser.parse(raw).value;
      // Sure stores outflows as positive entries.
      final amount = widget.account.isAsset || widget.account.isLiability
          ? -parsed
          : parsed;
      return (
        amount: displayMoney(context, amount, transaction.currency),
        trend: SureMoney.trendForAmount(amount),
        icon: amount >= 0 ? Icons.arrow_upward : Icons.arrow_downward,
      );
    } on FormatException {
      LogService.instance.error(
        'TransactionsListScreen',
        'Failed to parse transaction amount',
      );
      return (amount: raw, trend: MoneyTrend.neutral, icon: Icons.help_outline);
    }
  }

  Future<void> _loadCategories() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final categoriesProvider =
        Provider.of<CategoriesProvider>(context, listen: false);
    final accessToken = await authProvider.getValidAccessToken();
    if (accessToken != null) {
      await categoriesProvider.fetchCategories(accessToken: accessToken);
    }
  }

  String? _getCategoryDisplayName(String? categoryId, String? fallbackName) {
    if (categoryId == null) return fallbackName;
    final categoriesProvider = Provider.of<CategoriesProvider>(context);
    for (final cat in categoriesProvider.categories) {
      if (cat.id == categoryId) return cat.displayName;
    }
    return fallbackName;
  }

  List<OfflineTransaction> _getFilteredTransactions(
      List<OfflineTransaction> transactions) {
    if (_selectedCategoryIds.isEmpty) return transactions;
    return transactions
        .where((t) =>
            t.categoryId != null && _selectedCategoryIds.contains(t.categoryId))
        .toList();
  }

  Future<void> _loadTransactions() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final transactionsProvider =
        Provider.of<TransactionsProvider>(context, listen: false);

    final token = authProvider.getValidAccessToken();
    if (authProvider.isAuthenticated) {
      await transactionsProvider.fetchTransactions(
          accessToken: null, accountId: widget.account.id);
    }
    final accessToken = await token;
    if (!mounted || accessToken == null) return;
    await transactionsProvider.fetchTransactions(
      accessToken: accessToken,
      accountId: widget.account.id,
      forceSync: true,
    );
    if (!mounted) return;

    // The index flags split parents, so only those need a split lookup to
    // group their children under them; other rows cost no extra request.
    final splits =
        Provider.of<TransactionSplitsProvider>(context, listen: false);
    unawaited(splits.loadFlaggedParents(
      accessToken: accessToken,
      transactionIds: [
        for (final t in transactionsProvider.offlineTransactions)
          if (t.accountId == widget.account.id && t.splitParent == true && t.id != null)
            t.id!,
      ],
    ));
  }

  Future<void> _pullToRefresh() async {
    setState(() => _pullRefreshing = true);
    try {
      await _loadTransactions();
    } finally {
      if (mounted) setState(() => _pullRefreshing = false);
    }
  }

  /// Ids of cached rows the transactions index flags as split parents.
  Set<String> _flaggedSplitParents() {
    final transactions =
        Provider.of<TransactionsProvider>(context, listen: false)
            .offlineTransactions;
    return {
      for (final t in transactions)
        if (t.splitParent == true && t.id != null) t.id!,
    };
  }

  void _toggleSelectionMode() {
    setState(() {
      _isSelectionMode = !_isSelectionMode;
      if (!_isSelectionMode) {
        _selectedTransactions.clear();
      }
    });
  }

  /// Split parents and children can't be deleted like plain transactions: the
  /// server refuses a child, and deleting a parent cascades to its children,
  /// which this list would keep showing. Point the user at "Unsplit" instead.
  ///
  /// Rows the index flags as split parents are blocked straight away, even
  /// offline. Split children carry no flag, so every other row is checked
  /// with [TransactionSplitsProvider.checkBeforeDelete], and a lookup that
  /// fails while online blocks the delete.
  Future<bool> _blockSplitDelete(
    String? transactionId, {
    bool fresh = false,
  }) async {
    if (transactionId == null) return false;
    return _blockSplitDeletes([transactionId], fresh: fresh);
  }

  /// Checks every id in [transactionIds] and returns true (after telling the
  /// user why) when any of them must not be deleted. Split rows are dropped
  /// from the selection, since they can never be bulk-deleted.
  Future<bool> _blockSplitDeletes(
    List<String> transactionIds, {
    bool fresh = false,
  }) async {
    if (transactionIds.isEmpty) return false;
    final splits =
        Provider.of<TransactionSplitsProvider>(context, listen: false);
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final flagged = _flaggedSplitParents();
    final token = splits.isOnline ? await auth.getValidAccessToken() : null;
    if (!mounted) return true;

    final statuses = await Future.wait(
      transactionIds.map(
        (id) => flagged.contains(id)
            ? Future.value(SplitDeleteStatus.split)
            : splits.checkBeforeDelete(
                accessToken: token,
                transactionId: id,
                fresh: fresh,
              ),
      ),
    );
    if (!mounted) return true;

    final splitIds = <String>[
      for (var i = 0; i < transactionIds.length; i++)
        if (statuses[i] == SplitDeleteStatus.split) transactionIds[i],
    ];
    final anyUnknown = statuses.contains(SplitDeleteStatus.unknown);
    if (splitIds.isEmpty && !anyUnknown) return false;

    final l = AppLocalizations.of(context);
    if (splitIds.isNotEmpty && _selectedTransactions.any(splitIds.contains)) {
      setState(() => _selectedTransactions.removeAll(splitIds));
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          splitIds.isNotEmpty
              ? l.transactionsListSplitDeleteBlocked
              : l.transactionsListSplitStatusUnknown,
        ),
      ),
    );
    return true;
  }

  /// Rows whose split lookup is in flight; a repeat tap on one is ignored so a
  /// double tap can't select and then deselect it.
  final Set<String> _selectionLookups = {};

  Future<void> _toggleTransactionSelection(String transactionId) async {
    if (_selectionLookups.contains(transactionId)) return;
    // Decide select or deselect before the lookup, so the outcome doesn't
    // depend on the state after the await.
    final selecting = !_selectedTransactions.contains(transactionId);
    if (selecting) {
      // Selecting is for deleting, so check against the server now; the delete
      // re-checks only rows still unconfirmed (selected offline, say), which
      // keeps a bulk delete from issuing one lookup per row twice.
      _selectionLookups.add(transactionId);
      final bool blocked;
      try {
        blocked = await _blockSplitDelete(transactionId, fresh: true);
      } finally {
        _selectionLookups.remove(transactionId);
      }
      if (blocked) return;
    }
    // The lookup can take a round trip; the user may have left selection mode.
    if (!mounted || (selecting && !_isSelectionMode)) return;
    setState(() {
      if (selecting) {
        _selectedTransactions.add(transactionId);
      } else {
        _selectedTransactions.remove(transactionId);
      }
    });
  }

  Future<void> _deleteSelectedTransactions() async {
    if (_selectedTransactions.isEmpty) return;
    final l = AppLocalizations.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        final dl = AppLocalizations.of(context);
        return AlertDialog(
          title: Text(dl.transactionsListDeleteMultiTitle),
          content: Text(dl.transactionsListDeleteMultiContent),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(dl.commonCancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: Text(dl.commonDelete),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    // Re-check at delete time: a row selected offline (or whose lookup has
    // not succeeded) is looked up now, and known splits are refused.
    if (await _blockSplitDeletes(_selectedTransactions.toList())) {
      return;
    }
    if (!mounted || _selectedTransactions.isEmpty) return;

    final count = _selectedTransactions.length;
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final transactionsProvider =
        Provider.of<TransactionsProvider>(context, listen: false);

    final accessToken = await authProvider.getValidAccessToken();
    if (accessToken != null) {
      final success = await transactionsProvider.deleteMultipleTransactions(
        accessToken: accessToken,
        transactionIds: _selectedTransactions.toList(),
      );

      if (mounted) {
        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l.transactionsListDeletedMulti(count)),
              backgroundColor: Colors.green,
            ),
          );
          setState(() {
            _selectedTransactions.clear();
            _isSelectionMode = false;
          });
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l.transactionsListDeleteFailed),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _undoTransaction(OfflineTransaction transaction) async {
    final l = AppLocalizations.of(context);
    final transactionsProvider =
        Provider.of<TransactionsProvider>(context, listen: false);
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final isPending = transaction.syncStatus == SyncStatus.pending;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        final dl = AppLocalizations.of(context);
        return AlertDialog(
          title: Text(dl.transactionsListUndoTitle),
          content: Text(
            isPending
                ? dl.transactionsListUndoRemovePending
                : dl.transactionsListUndoRestoreConfirm,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(dl.commonCancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(dl.commonUndo),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    final success = await transactionsProvider.undoPendingTransaction(
      localId: transaction.localId,
      syncStatus: transaction.syncStatus,
    );

    if (mounted) {
      scaffoldMessenger.showSnackBar(
        SnackBar(
          content: Text(
            success
                ? (isPending
                    ? l.transactionsListUndoPendingRemoved
                    : l.transactionsListUndoRestored)
                : l.transactionsListUndoFailed,
          ),
          backgroundColor: success ? Colors.green : Colors.red,
        ),
      );
    }
  }

  Future<void> _editTransaction(OfflineTransaction transaction) async {
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => TransactionEditScreen(transaction: transaction),
      ),
    );

    if (updated == true && mounted) {
      await _loadTransactions();
    }
  }

  Future<bool> _confirmAndDeleteTransaction(Transaction transaction) async {
    if (transaction.id == null) return false;
    if (await _blockSplitDelete(transaction.id, fresh: true)) return false;
    if (!mounted) return false;

    // Show confirmation dialog
    // Capture providers and localizations before async gap
    final l = AppLocalizations.of(context);
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final transactionsProvider =
        Provider.of<TransactionsProvider>(context, listen: false);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        final dl = AppLocalizations.of(context);
        return AlertDialog(
          title: Text(dl.transactionsListDeleteTitle),
          content:
              Text(dl.transactionsListDeleteSingleContent(transaction.name)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(dl.commonCancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: Text(dl.commonDelete),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return false;

    // Perform the deletion
    final accessToken = await authProvider.getValidAccessToken();

    if (accessToken == null) {
      scaffoldMessenger.showSnackBar(
        SnackBar(
          content: Text(l.transactionsListDeleteNoToken),
          backgroundColor: Colors.red,
        ),
      );
      return false;
    }

    final success = await transactionsProvider.deleteTransaction(
      accessToken: accessToken,
      transactionId: transaction.id!,
    );

    if (mounted) {
      scaffoldMessenger.showSnackBar(
        SnackBar(
          content: Text(
            success
                ? l.transactionsListDeletedSuccess
                : l.transactionsListSingleDeleteFailed,
          ),
          backgroundColor: success ? Colors.green : Colors.red,
        ),
      );
    }

    return success;
  }

  void _showAddTransactionForm() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => TransactionFormScreen(account: widget.account),
    ).then((_) {
      if (mounted) {
        _loadTransactions();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final categories = context.watch<CategoriesProvider>();
    final provider = context.watch<TransactionsProvider>();
    final hideAmounts = context.watch<PrivacyProvider>().hidden;
    final allTransactions = provider.offlineTransactions
        .where((transaction) => transaction.accountId == widget.account.id)
        .toList();
    final transactions = _getFilteredTransactions(allTransactions);
    final splits = transactions.isEmpty
        ? null
        : context.watch<TransactionSplitsProvider>();
    final flaggedParents = {
      for (final t in transactions)
        if (t.splitParent == true && t.id != null) t.id!,
    };
    final entries = splits == null
        ? const <SplitListEntry<OfflineTransaction>>[]
        : groupSplitEntries<OfflineTransaction>(
            transactions,
            idOf: (transaction) => transaction.id,
            childIdsOf: (id) => splitChildIdsForList(
              id,
              splits: splits,
              flaggedParents: flaggedParents,
            ),
            parentIdOf: splits.parentIdFor,
          );

    return Scaffold(
      appBar: AppBar(
        title: SureAppBarTitle(
          title: widget.account.name,
          isRefreshing: provider.isLoading || _pullRefreshing,
          showRefreshSpinner: !_pullRefreshing && allTransactions.isNotEmpty,
          refreshFailed: allTransactions.isNotEmpty && provider.error != null,
          onRetry: _loadTransactions,
        ),
        actions: [
          if (_isSelectionMode)
            IconButton(
              icon: const Icon(Icons.delete),
              onPressed: _selectedTransactions.isEmpty
                  ? null
                  : _deleteSelectedTransactions,
            ),
          IconButton(
            icon: Icon(_isSelectionMode ? Icons.close : Icons.checklist),
            onPressed: _toggleSelectionMode,
          ),
        ],
      ),
      body: SureRefreshScrollView(
        onRefresh: _pullToRefresh,
        slivers: [
          SliverToBoxAdapter(
            child: AccountDetailHeader(
              account: widget.account,
              accountDetailService: widget.accountDetailService,
            ),
          ),
          if (allTransactions.isNotEmpty &&
              !categories.isLoading &&
              categories.categories.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: SureSpacing.sm),
                child: CategoryFilter(
                  availableCategories: categories.categories,
                  selectedCategoryIds: _selectedCategoryIds,
                  onSelectionChanged: (ids) =>
                      setState(() => _selectedCategoryIds = ids),
                ),
              ),
            ),
          if (entries.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _pullRefreshing && allTransactions.isEmpty
                  ? const SizedBox.shrink()
                  : provider.isLoading && allTransactions.isEmpty
                      ? const SureLoading()
                      : provider.error != null && allTransactions.isEmpty
                          ? SureStatus.loadError(onRetry: _loadTransactions)
                          : SureStatus(
                              icon: Icons.receipt_long_outlined,
                              title: allTransactions.isEmpty
                                  ? l.transactionsListNoTransactionsYet
                                  : l.transactionsListNoCategoryMatch,
                              detail: allTransactions.isEmpty
                                  ? l.transactionsListEmptyAddFirst
                                  : null,
                            ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                  16, 8, 16, 88 + MediaQuery.paddingOf(context).bottom),
              sliver: SliverList.builder(
                itemCount: entries.length,
                itemBuilder: (context, index) {
                  final entry = entries[index];
                  return _transactionRow(
                    entry.item,
                    role: entry.role,
                    grouped: entry.grouped,
                    hideAmounts: hideAmounts,
                  );
                },
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddTransactionForm,
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _transactionRow(
    OfflineTransaction transaction, {
    required SplitRole role,
    required bool grouped,
    required bool hideAmounts,
  }) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context).textTheme;
    final display = _displayAmount(transaction);
    final color = SureMoney.color(context, display.trend);
    final id = transaction.id;
    final syncStatus = transaction.syncStatus;
    final isPending = syncStatus == SyncStatus.pending ||
        syncStatus == SyncStatus.pendingDelete;
    final isSplitParent = role == SplitRole.parent;
    final category = _getCategoryDisplayName(
        transaction.categoryId, transaction.categoryName);
    final subtitle = [
      displayDate(context, transaction.date),
      if (isSplitParent) l.splitBadge,
      if (category != null && category.isNotEmpty) category,
      if (transaction.merchantName case final String merchant)
        if (merchant.isNotEmpty && merchant != transaction.name) merchant,
      ...transaction.tagNames.where((name) => name.isNotEmpty),
    ].join(' · ');
    final VoidCallback? onTap;
    if (_isSelectionMode && id != null) {
      onTap = () => _toggleTransactionSelection(id);
    } else if (syncStatus == SyncStatus.synced) {
      onTap = () => _editTransaction(transaction);
    } else {
      onTap = null;
    }

    return Padding(
      key: ValueKey('account-row-${transaction.localId}'),
      padding: EdgeInsetsDirectional.only(
        bottom: SureSpacing.sm,
        start: grouped ? SureSpacing.xl : 0,
      ),
      child: Dismissible(
        key: ValueKey(transaction.localId),
        direction: _isSelectionMode
            ? DismissDirection.none
            : DismissDirection.endToStart,
        background: Container(
          alignment: AlignmentDirectional.centerEnd,
          padding: const EdgeInsetsDirectional.only(end: SureSpacing.xl),
          decoration: BoxDecoration(
            color: palette.destructive,
            borderRadius: BorderRadius.circular(SureTokens.radiusLg),
          ),
          child:
              Icon(Icons.delete, color: Theme.of(context).colorScheme.onError),
        ),
        confirmDismiss: (_) => _confirmAndDeleteTransaction(transaction),
        child: Opacity(
          opacity: isPending || isSplitParent ? 0.5 : 1,
          child: SureCard(
            padding: EdgeInsets.zero,
            child: SureListRow(
              title: transaction.name,
              subtitle: subtitle,
              onTap: onTap,
              leading: _isSelectionMode
                  ? Checkbox(
                      value: id != null && _selectedTransactions.contains(id),
                      onChanged: id == null
                          ? null
                          : (_) => _toggleTransactionSelection(id),
                    )
                  : Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: .10),
                        borderRadius:
                            BorderRadius.circular(SureTokens.radiusMd),
                      ),
                      child: Icon(
                        role == SplitRole.child && !grouped
                            ? Icons.call_split
                            : display.icon,
                        size: 18,
                        color: color,
                      ),
                    ),
              trailing: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * .34,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    MoneyText(
                      MoneyMasker.mask(display.amount, hidden: hideAmounts),
                      trend: display.trend,
                      overflow: TextOverflow.ellipsis,
                      style: theme.titleSmall,
                    ),
                    if (isPending || syncStatus == SyncStatus.failed)
                      SyncStatusBadge(syncStatus: syncStatus, compact: true),
                    if (isPending)
                      TextButton(
                        onPressed: () => _undoTransaction(transaction),
                        child: Text(l.commonUndo),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
