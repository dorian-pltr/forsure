import '../widgets/sure_status.dart';
import '../utils/finance_display.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../models/transaction.dart';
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
import '../utils/amount_parser.dart';
import '../utils/money_masker.dart';
import '../widgets/money_text.dart';
import '../widgets/sure_app_bar_title.dart';
import '../widgets/sure_list_group.dart';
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
  final _client = http.Client();
  Map<String, JsonRow> _transfers = {};
  DateTime? _lastLoadedAt;
  bool _isRefreshing = false;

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
      if (mounted) setState(() => _transfers = pairs);
    } catch (_) {
      if (mounted) setState(() => _transfers = {});
    }
  }

  bool _initialLoading = true;
  int _transactionLimit = 20;
  final List<int> _limitOptions = [10, 20, 50, 100];

  @override
  void initState() {
    super.initState();
    CacheRepository.instance.addInvalidationListener(_onCacheInvalidated);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadAllTransactions();
    });
  }

  Future<void> _loadAllTransactions() async {
    final authProvider = context.read<AuthProvider>();
    final transactionsProvider = context.read<TransactionsProvider>();

    final accessToken = await authProvider.getValidAccessToken();

    if (!mounted) return;
    if (accessToken != null) {
      // Load transactions for all accounts
      await transactionsProvider.fetchTransactions(
        accessToken: accessToken,
        forceSync: false,
      );
      if (mounted) {
        _lastLoadedAt = DateTime.now();
        setState(() => _initialLoading = false);
        await _loadPairs(accessToken, transactionsProvider.transactions);
      }
    }
    if (mounted) setState(() => _initialLoading = false);
  }

  Future<void> refreshIfStale() async {
    if (_isRefreshing) return;
    if (_lastLoadedAt == null ||
        DateTime.now().difference(_lastLoadedAt!) > _staleAfter) {
      await _refreshTransactions();
    }
  }

  Future<void> _refreshTransactions() async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    try {
      final authProvider = context.read<AuthProvider>();
      final transactionsProvider = context.read<TransactionsProvider>();

      final accessToken = await authProvider.getValidAccessToken();

      if (accessToken != null) {
        await transactionsProvider.fetchTransactions(
          accessToken: accessToken,
          forceSync: true,
        );
        if (mounted) {
          _lastLoadedAt = DateTime.now();
          await _loadPairs(accessToken, transactionsProvider.transactions);
        }
      }
    } finally {
      _isRefreshing = false;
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
    final colorScheme = Theme.of(context).colorScheme;
    final transactionsProvider = context.watch<TransactionsProvider>();
    final hideAmounts = context.watch<PrivacyProvider>().hidden;

    final recentTransactions = _getSortedTransactions(
      transactionsProvider.transactions,
    );

    return Scaffold(
      appBar: AppBar(
        title: SureAppBarTitle(
          title: widget.appBarActions.isEmpty
              ? l.recentTransactionsTitle
              : l.navTransactions,
          updatedAt: _lastLoadedAt,
          isRefreshing: _initialLoading ||
              _isRefreshing ||
              transactionsProvider.isLoading,
          refreshingLabel: _initialLoading && recentTransactions.isEmpty
              ? (l.localeName.startsWith('fr') ? 'Chargement…' : 'Loading…')
              : null,
          errorText: transactionsProvider.error != null &&
                  recentTransactions.isNotEmpty
              ? (l.localeName.startsWith('fr')
                  ? 'Actualisation impossible · Réessayer'
                  : 'Refresh failed · Try Again')
              : null,
          onRetry: transactionsProvider.error != null &&
                  recentTransactions.isNotEmpty
              ? _refreshTransactions
              : null,
        ),
        centerTitle: widget.appBarActions.isEmpty ? null : false,
        actions: [
          PopupMenuButton<int>(
            initialValue: _transactionLimit,
            icon: const Icon(Icons.filter_list),
            tooltip: l.recentTransactionsDisplayLimit,
            onSelected: (int value) {
              setState(() {
                _transactionLimit = value;
              });
            },
            itemBuilder: (context) => _limitOptions.map((limit) {
              return PopupMenuItem<int>(
                value: limit,
                child: Row(
                  children: [
                    if (limit == _transactionLimit)
                      Icon(Icons.check, color: colorScheme.primary, size: 20)
                    else
                      const SizedBox(width: 20),
                    const SizedBox(width: 8),
                    Text(l.recentTransactionsShowN(limit)),
                  ],
                ),
              );
            }).toList(),
          ),
          ...widget.appBarActions,
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshTransactions,
        child: (_initialLoading || transactionsProvider.isLoading) &&
                recentTransactions.isEmpty
            ? (_isRefreshing ? const SizedBox.shrink() : const SureLoading())
            : recentTransactions.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                        16, 48, 16, 48 + MediaQuery.paddingOf(context).bottom),
                    children: [
                      transactionsProvider.error != null
                          ? SureStatus(
                              title: l.activityUnavailable,
                              onRetry: _refreshTransactions)
                          : SureStatus(
                              icon: Icons.receipt_long_outlined,
                              title: l.recentTransactionsEmpty,
                              detail: l.recentTransactionsPullToRefresh),
                    ],
                  )
                : _buildGroupedTransactionsList(
                    context,
                    l,
                    recentTransactions,
                    hideAmounts,
                  ),
      ),
    );
  }

  String _dayHeader(BuildContext context, String rawDate) {
    final l = AppLocalizations.of(context);
    final isFr = l.localeName.startsWith('fr');
    final parsed = DateTime.tryParse(rawDate);
    if (parsed == null) return rawDate;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(parsed.year, parsed.month, parsed.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return isFr ? 'Aujourd’hui' : 'Today';
    if (diff == 1) return isFr ? 'Hier' : 'Yesterday';
    return DateFormat.yMMMd(l.localeName).format(day);
  }

  Widget _buildGroupedTransactionsList(
    BuildContext context,
    AppLocalizations l,
    List<Transaction> recentTransactions,
    bool hideAmounts,
  ) {
    final groups = <String, List<Transaction>>{};
    for (final tx in recentTransactions) {
      (groups[tx.date] ??= []).add(tx);
    }
    final palette = SureColors.of(context).palette;

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        SureSpacing.xl,
        SureSpacing.md,
        SureSpacing.xl,
        MediaQuery.paddingOf(context).bottom + 96,
      ),
      itemCount: groups.length,
      itemBuilder: (context, index) {
        final dateKey = groups.keys.elementAt(index);
        final dayTxs = groups[dateKey]!;
        return SureListGroup(
          header: _dayHeader(context, dateKey),
          margin: const EdgeInsets.only(bottom: SureSpacing.lg),
          children: [
            for (final transaction in dayTxs)
              if (_transfers[transaction.id] != null)
                _buildTransferRow(
                  context,
                  l,
                  _transfers[transaction.id]!,
                  palette,
                  hideAmounts,
                )
              else
                _buildTransactionItem(
                  context,
                  transaction,
                  hideAmounts,
                ),
          ],
        );
      },
    );
  }

  Widget _buildTransferRow(
    BuildContext context,
    AppLocalizations l,
    Map<String, dynamic> pair,
    SurePalette palette,
    bool hideAmounts,
  ) {
    final out = pair['outflow_transaction'];
    final into = pair['inflow_transaction'];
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
        '${out['account']['name']} → ${into['account']['name']}',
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
          Padding(
            padding: const EdgeInsets.fromLTRB(58, 4, 14, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${leg['name']}', style: theme.bodySmall),
                      Text(
                        '${leg['date']} · ${leg['account']['name']}',
                        style: theme.labelSmall
                            ?.copyWith(color: palette.textSecondary),
                      ),
                    ],
                  ),
                ),
                Text(
                  hideAmounts ? '•••' : '${leg['amount']}',
                  style: SureMoney.tabular(theme.bodySmall),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildTransactionItem(
      BuildContext context, Transaction transaction, bool hideAmounts) {
    final account = _getAccount(transaction.accountId);
    final accountName = account?.name ??
        AppLocalizations.of(context).recentTransactionsUnknownAccount;
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context).textTheme;

    double? amount;
    try {
      amount = double.tryParse(transaction.amountDecimal ?? '') ??
          AmountParser.parse(transaction.amount, locale: 'en').value;
    } on FormatException {
      // Keep the list renderable if the server returns a malformed amount.
    }

    // For asset accounts and liability accounts, flip the sign to match accounting conventions
    if (amount != null &&
        (account?.isAsset == true || account?.isLiability == true)) {
      amount = -amount;
    }

    // Determine display properties based on final amount. The semantic color
    // comes from the Sure design-system tokens (success/destructive/subdued)
    // via MoneyTrend, instead of raw Colors.green/red.
    final isPositive = amount == null || amount >= 0;
    final moneyTrend = SureMoney.trendForAmount(amount);
    final amountColor = SureMoney.color(context, moneyTrend);
    final sign = amount == null
        ? ''
        : isPositive
            ? '+'
            : '-';

    final subtitleText =
        transaction.notes != null && transaction.notes!.isNotEmpty
            ? '$accountName · ${transaction.notes!}'
            : accountName;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: amountColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              amount == null
                  ? Icons.help_outline
                  : isPositive
                      ? Icons.arrow_upward
                      : Icons.arrow_downward,
              size: 18,
              color: amountColor,
            ),
          ),
          const SizedBox(width: 12),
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
                const SizedBox(height: 2),
                Text(
                  subtitleText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.bodySmall?.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          MoneyText(
            MoneyMasker.mask(
              amount == null
                  ? transaction.amount
                  : '$sign${displayMoney(context, amount.abs(), transaction.currency)}',
              hidden: hideAmounts,
            ),
            trend: moneyTrend,
            style: theme.titleSmall?.copyWith(
              fontWeight: SureTokens.weightSemibold,
            ),
          ),
        ],
      ),
    );
  }
}
