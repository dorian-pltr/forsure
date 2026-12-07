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
import '../theme/sure_tokens.dart';
import '../providers/privacy_provider.dart';
import '../utils/amount_parser.dart';
import '../utils/money_masker.dart';
import '../widgets/money_text.dart';
import '../widgets/sure_app_bar_title.dart';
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
                : ListView.separated(
                    padding: EdgeInsets.only(
                        bottom: MediaQuery.paddingOf(context).bottom + 16),
                    itemCount: recentTransactions.length,
                    separatorBuilder: (context, index) => Divider(
                      height: 1,
                      color: colorScheme.outlineVariant,
                    ),
                    itemBuilder: (context, index) {
                      final transaction = recentTransactions[index];
                      final pair = _transfers[transaction.id];
                      if (pair != null) {
                        final out = pair['outflow_transaction'],
                            into = pair['inflow_transaction'];
                        return ExpansionTile(
                            leading: const Icon(Icons.swap_horiz),
                            title: Text(
                                '${out['account']['name']} → ${into['account']['name']}'),
                            subtitle: Text(l.internalTransfer),
                            trailing:
                                Text(hideAmounts ? '•••' : '${pair['amount']}'),
                            children: [
                              for (final leg in [out, into])
                                ListTile(
                                    title: Text('${leg['name']}'),
                                    subtitle: Text(
                                        '${leg['date']} · ${leg['account']['name']}'),
                                    trailing: Text(hideAmounts
                                        ? '•••'
                                        : '${leg['amount']}'))
                            ]);
                      }
                      return _buildTransactionItem(
                        context,
                        transaction,
                        colorScheme,
                        hideAmounts,
                      );
                    },
                  ),
      ),
    );
  }

  Widget _buildTransactionItem(BuildContext context, Transaction transaction,
      ColorScheme colorScheme, bool hideAmounts) {
    final account = _getAccount(transaction.accountId);
    final accountName = account?.name ??
        AppLocalizations.of(context).recentTransactionsUnknownAccount;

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

    String formattedDate;
    try {
      final date = DateTime.parse(transaction.date);
      formattedDate =
          DateFormat.yMMMd(Localizations.localeOf(context).toString())
              .format(date);
    } catch (e) {
      formattedDate = transaction.date;
    }

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: amountColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          amount == null
              ? Icons.help_outline
              : isPositive
                  ? Icons.arrow_upward
                  : Icons.arrow_downward,
          color: amountColor,
        ),
      ),
      title: Text(
        transaction.name,
        style: const TextStyle(fontWeight: SureTokens.weightMedium),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 4),
          Text(
            accountName,
            style: TextStyle(
              fontSize: 12,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            formattedDate,
            style: TextStyle(
              fontSize: 11,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          if (transaction.notes != null && transaction.notes!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              transaction.notes!,
              style: TextStyle(
                fontSize: 11,
                color: colorScheme.onSurfaceVariant,
                fontStyle: FontStyle.italic,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
      trailing: MoneyText(
        MoneyMasker.mask(
          amount == null
              ? transaction.amount
              : '$sign${displayMoney(context, amount.abs(), transaction.currency)}',
          hidden: hideAmounts,
        ),
        trend: moneyTrend,
        style: const TextStyle(
          fontWeight: SureTokens.weightMedium,
          fontSize: 16,
        ),
      ),
    );
  }
}
