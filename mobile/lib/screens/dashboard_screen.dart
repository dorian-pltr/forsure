import '../widgets/sure_app_bar_title.dart';
import '../widgets/sure_refresh_scroll_view.dart';
import '../widgets/sure_status.dart';
import '../utils/finance_display.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/account.dart';
import '../providers/auth_provider.dart';
import '../providers/accounts_provider.dart';
import '../providers/privacy_provider.dart';
import '../providers/transactions_provider.dart';
import '../services/cache_repository.dart';
import '../services/preferences_service.dart';
import '../utils/money_masker.dart';
import '../widgets/account_card.dart';
import '../widgets/connectivity_banner.dart';
import '../widgets/money_text.dart';
import '../widgets/net_worth_card.dart';
import '../widgets/currency_filter.dart';
import '../widgets/sure_card.dart';
import '../widgets/sure_icon.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';
import '../theme/sure_typography.dart';
import '../widgets/portfolio_overview.dart';
import 'transactions_list_screen.dart';
import '../l10n/app_localizations.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, this.onInvest, this.appBarActions});

  final VoidCallback? onInvest;
  final List<Widget>? appBarActions;

  @override
  DashboardScreenState createState() => DashboardScreenState();
}

class DashboardScreenState extends State<DashboardScreen> {
  // Filter state
  AccountFilter _accountFilter = AccountFilter.all;
  Set<String> _selectedCurrencies = {};

  // Group by type state
  bool _groupByType = false;
  final Set<String> _collapsedGroups = {};

  @override
  void initState() {
    super.initState();
    _loadAccounts();
    _loadPreferences();
    CacheRepository.instance.addInvalidationListener(_onCacheInvalidated);

  }

  @override
  void dispose() {
    CacheRepository.instance.removeInvalidationListener(_onCacheInvalidated);
    super.dispose();
  }

  void _onCacheInvalidated(Set<String> tags) {
    if (tags.contains(CacheTags.accounts) ||
        tags.contains(CacheTags.transactions)) {
      _lastAutoRefreshAt = null;
    }
  }

  Future<void> _loadAccounts() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final accountsProvider = Provider.of<AccountsProvider>(context, listen: false);
    
    final token = authProvider.getValidAccessToken();
    await accountsProvider.hydrateLocal();
    final accessToken = await token;
    if (!mounted) return;
    await accountsProvider.fetchAccounts(accessToken: accessToken, forceSync: true);
    if (mounted && accountsProvider.errorMessage == null) {
      _lastAutoRefreshAt = accountsProvider.lastUpdatedAt;
    }
    
    // Check if unauthorized
    if (mounted && accountsProvider.errorMessage == 'unauthorized') {
      await authProvider.logout();
    }
  }

  Future<void> _loadPreferences() async {
    final groupByType = await PreferencesService.instance.getGroupByType();
    if (mounted) {
      setState(() {
        _groupByType = groupByType;
      });
    }
  }

  static const _staleAfter = CacheTtls.accounts;
  DateTime? _lastAutoRefreshAt;
  bool _isRefreshing = false;
  bool _pullRefreshing = false;
  bool _refreshFailed = false;

  void reloadPreferences() {
    _loadPreferences();
  }

  Future<void> refreshIfStale({bool force = false}) async {
    final accountsProvider = context.read<AccountsProvider>();
    if (_isRefreshing || accountsProvider.isLoading) return;
    if (!force && _lastAutoRefreshAt != null &&
        DateTime.now().difference(_lastAutoRefreshAt!) <= _staleAfter) {
      return;
    }
    final authProvider = context.read<AuthProvider>();
    final accessToken = await authProvider.getValidAccessToken();
    if (!mounted || accessToken == null) return;
    await accountsProvider.fetchAccounts(
      accessToken: accessToken,
      forceSync: true,
    );
    if (mounted && accountsProvider.errorMessage == null) {
      _lastAutoRefreshAt = accountsProvider.lastUpdatedAt;
    }
  }

  Future<void> _handleRefresh({bool fromPull = false}) async {
    if (_isRefreshing) return;
    final auth = context.read<AuthProvider>();
    final transactions = context.read<TransactionsProvider>();
    final accounts = context.read<AccountsProvider>();
    setState(() {
      _isRefreshing = true;
      _pullRefreshing = fromPull;
      _refreshFailed = false;
    });
    var failed = false;
    try {
      final token = await auth.getValidAccessToken();
      if (!mounted) return;
      if (token == null) {
        failed = true;
        return;
      }
      await transactions.syncTransactions(accessToken: token);
      if (!mounted) return;
      await accounts.fetchAccounts(accessToken: token, forceSync: true);
      failed = transactions.error != null || accounts.errorMessage != null;
      if (mounted && accounts.errorMessage == null) {
        _lastAutoRefreshAt = accounts.lastUpdatedAt;
      }
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshing = false;
          _pullRefreshing = false;
          _refreshFailed = failed;
        });
      }
    }
  }

  String _formatAmount(String currency, double amount) =>
      displayMoney(context, amount, currency);

  Set<String> _getAllCurrencies(AccountsProvider accountsProvider) {
    final currencies = <String>{};
    for (var account in accountsProvider.accounts) {
      currencies.add(account.currency);
    }
    return currencies;
  }

  List<Account> _getFilteredAccounts(AccountsProvider accountsProvider) {
    var accounts = accountsProvider.accounts.toList();

    // Filter by account type
    switch (_accountFilter) {
      case AccountFilter.assets:
        accounts = accounts.where((a) => a.isAsset).toList();
        break;
      case AccountFilter.liabilities:
        accounts = accounts.where((a) => a.isLiability).toList();
        break;
      case AccountFilter.all:
        // Show all accounts (assets and liabilities)
        accounts = accounts.where((a) => a.isAsset || a.isLiability).toList();
        break;
    }

    // Filter by currency if any selected
    if (_selectedCurrencies.isNotEmpty) {
      accounts = accounts.where((a) => _selectedCurrencies.contains(a.currency)).toList();
    }

    return accounts;
  }

  Future<void> _openAccount(Account account) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TransactionsListScreen(account: account),
      ),
    );

    // Refresh accounts when returning from transaction list
    if (mounted) {
      await _loadAccounts();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);

    final accountsProvider = context.watch<AccountsProvider>();
    final hasAccounts = accountsProvider.accounts.isNotEmpty;
    final loading = _isRefreshing ||
        accountsProvider.isLoading ||
        accountsProvider.isInitializing;
    final loadFailed = _refreshFailed || accountsProvider.errorMessage != null;
    final refreshFailed = loadFailed || accountsProvider.isBalanceSheetStale;
    return Scaffold(
      appBar: widget.appBarActions == null
          ? null
          : AppBar(
              automaticallyImplyLeading: false,
              centerTitle: false,
              title: SureAppBarTitle(
                title: l.navHome,
                updatedAt: accountsProvider.lastUpdatedAt,
                isRefreshing: loading,
                showRefreshSpinner: !_pullRefreshing && hasAccounts,
                refreshingLabel: hasAccounts ? null : l.loadingState,
                isStale: accountsProvider.isBalanceSheetStale,
                refreshFailed: hasAccounts && refreshFailed,
                onRetry: _handleRefresh,
              ),
              actions: widget.appBarActions,
            ),
      body: Column(
        children: [
          const ConnectivityBanner(),
          Expanded(
            child: SureRefreshScrollView(
              onRefresh: () => _handleRefresh(fromPull: true),
              slivers: [
                if (!hasAccounts)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: loading
                        ? (_pullRefreshing
                            ? const SizedBox.shrink()
                            : const SureLoading())
                        : loadFailed
                            ? SureStatus.loadError(onRetry: _handleRefresh)
                            : SureStatus(
                                icon: Icons.account_balance_wallet_outlined,
                                title: l.dashboardNoAccounts,
                                detail: l.dashboardNoAccountsSubtitle,
                                onRetry: _handleRefresh,
                                actionLabel: l.commonRefresh,
                              ),
                  )
                else ...[
                  // Net Worth Card with Asset/Liability filter
                  SliverToBoxAdapter(
                    child: NetWorthCard(
                      assetTotalsByCurrency:
                          accountsProvider.assetTotalsByCurrency,
                      liabilityTotalsByCurrency:
                          accountsProvider.liabilityTotalsByCurrency,
                      currentFilter: _accountFilter,
                      onFilterChanged: (filter) {
                        setState(() {
                          _accountFilter = filter;
                        });
                      },
                      formatAmount: _formatAmount,
                      netWorthFormatted:
                          accountsProvider.netWorthAmount != null &&
                                  accountsProvider.familyCurrency != null
                              ? displayMoney(
                                  context,
                                  accountsProvider.netWorthAmount!,
                                  accountsProvider.familyCurrency!)
                              : accountsProvider.netWorthFormatted,
                      isStale: accountsProvider.isBalanceSheetStale,
                      isLoading: accountsProvider.isLoading,
                    ),
                  ),

                  SliverToBoxAdapter(
                    child: PortfolioOverview(
                      accounts: accountsProvider.accounts,
                      onInvest: widget.onInvest,
                    ),
                  ),

                  // Currency filter
                  SliverToBoxAdapter(
                    child: CurrencyFilter(
                      availableCurrencies: _getAllCurrencies(accountsProvider),
                      selectedCurrencies: _selectedCurrencies,
                      onSelectionChanged: (currencies) {
                        setState(() {
                          _selectedCurrencies = currencies;
                        });
                      },
                    ),
                  ),

                  // Spacing
                  const SliverToBoxAdapter(
                    child: SizedBox(height: 8),
                  ),

                  // Filtered accounts section
                  ..._buildFilteredAccountsSection(accountsProvider),

                  // Bottom padding
                  SliverToBoxAdapter(
                    child: SizedBox(
                        height: 24 + MediaQuery.paddingOf(context).bottom),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildFilteredAccountsSection(
      AccountsProvider accountsProvider) {
    final filteredAccounts = _getFilteredAccounts(accountsProvider);
    final l = AppLocalizations.of(context);

    final palette = SureColors.of(context).palette;

    if (filteredAccounts.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(SureSpacing.huge),
              child: Column(
                children: [
                  SureIcon(
                    SureIcons.wallet,
                    size: 48,
                    color: palette.textSubdued,
                  ),
                  const SizedBox(height: SureSpacing.xl),
                  Text(
                    l.dashboardFilterEmpty,
                    style: TextStyle(
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ];
    }

    // Sort accounts: by type, then currency, then balance
    filteredAccounts.sort((a, b) {
      if (a.isAsset && !b.isAsset) return -1;
      if (!a.isAsset && b.isAsset) return 1;
      int typeComparison = a.accountType.compareTo(b.accountType);
      if (typeComparison != 0) return typeComparison;
      int currencyComparison = a.currency.compareTo(b.currency);
      if (currencyComparison != 0) return currencyComparison;
      return b.balanceAsDouble.compareTo(a.balanceAsDouble);
    });

    if (_groupByType) {
      return _buildGroupedAccountsList(filteredAccounts);
    }

    return _buildFlatAccountsList(filteredAccounts);
  }

  List<Widget> _buildFlatAccountsList(List<Account> accounts) {
    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final account = accounts[index];
              return AccountCard(
                account: account,
                onTap: () => _openAccount(account),
                onSwipe: () => _openAccount(account),
              );
            },
            childCount: accounts.length,
          ),
        ),
      ),
    ];
  }

  List<Widget> _buildGroupedAccountsList(List<Account> accounts) {
    final groups = <String, List<Account>>{};
    for (final account in accounts) {
      groups.putIfAbsent(account.accountType, () => []).add(account);
    }

    final slivers = <Widget>[];
    for (final entry in groups.entries) {
      final accountType = entry.key;
      final groupAccounts = entry.value;
      final isCollapsed = _collapsedGroups.contains(accountType);
      final displayName = accountTypeName(context, groupAccounts.first);

      slivers.add(
        SliverToBoxAdapter(
          child: _AccountGroupCard(
            title: displayName,
            accountType: accountType,
            accounts: groupAccounts,
            isCollapsed: isCollapsed,
            onToggle: () {
              setState(() {
                if (isCollapsed) {
                  _collapsedGroups.remove(accountType);
                } else {
                  _collapsedGroups.add(accountType);
                }
              });
            },
            onAccountTap: _openAccount,
          ),
        ),
      );
    }

    return slivers;
  }
}

class _AccountGroupCard extends StatelessWidget {
  final String title;
  final String accountType;
  final List<Account> accounts;
  final bool isCollapsed;
  final VoidCallback onToggle;
  final ValueChanged<Account> onAccountTap;

  const _AccountGroupCard({
    required this.title,
    required this.accountType,
    required this.accounts,
    required this.isCollapsed,
    required this.onToggle,
    required this.onAccountTap,
  });

  String _getTypeIconName() {
    switch (accountType) {
      case 'depository':
        return SureIcons.landmark;
      case 'credit_card':
        return SureIcons.creditCard;
      case 'investment':
        return SureIcons.trendingUp;
      case 'loan':
        return SureIcons.receipt;
      case 'property':
        return SureIcons.house;
      case 'vehicle':
        return SureIcons.car;
      case 'crypto':
        return SureIcons.bitcoin;
      case 'other_asset':
        return SureIcons.shapes;
      case 'other_liability':
        return SureIcons.handCoins;
      default:
        return SureIcons.wallet;
    }
  }

  Color _accentColor(BuildContext context) {
    final palette = SureColors.of(context).palette;
    switch (accountType) {
      case 'crypto':
        return palette.success;
      case 'depository':
      case 'investment':
        return palette.info;
      case 'credit_card':
      case 'loan':
      case 'other_liability':
        return palette.destructive;
      default:
        return palette.textSecondary;
    }
  }

  String _groupTotal(BuildContext context, bool hidden) {
    final byCurrency = <String, double>{};
    for (final account in accounts) {
      byCurrency[account.currency] =
          (byCurrency[account.currency] ?? 0.0) + account.balanceAsDouble;
    }
    return byCurrency.entries
        .map((e) => MoneyMasker.mask(
              displayMoney(context, e.value, e.key),
              hidden: hidden,
            ))
        .join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context).textTheme;
    final hidden = context.watch<PrivacyProvider>().hidden;
    final accent = _accentColor(context);

    return SureCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(SureTokens.radiusLg),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: SureIcon(
                        _getTypeIconName(),
                        size: 17,
                        color: accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.titleSmall?.copyWith(
                              fontWeight: SureTokens.weightSemibold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 1),
                          decoration: BoxDecoration(
                            color: palette.surfaceInset,
                            borderRadius:
                                BorderRadius.circular(SureTokens.radiusLg),
                          ),
                          child: Text(
                            accounts.length.toString(),
                            style: TextStyle(
                              color: palette.textSecondary,
                              fontWeight: SureTokens.weightMedium,
                              fontSize: SureTypography.xs,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _groupTotal(context, hidden),
                    style: SureMoney.tabular(
                      theme.titleSmall?.copyWith(
                        fontWeight: SureTokens.weightSemibold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  SureIcon(
                    isCollapsed ? SureIcons.chevronDown : SureIcons.chevronUp,
                    size: SureIconSize.md,
                    color: palette.textSubdued,
                  ),
                ],
              ),
            ),
          ),
          if (!isCollapsed)
            Container(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              decoration: BoxDecoration(
                color: palette.surfaceInset,
                borderRadius: BorderRadius.circular(10),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (var i = 0; i < accounts.length; i++) ...[
                    if (i > 0)
                      Divider(height: 1, color: palette.borderSecondary),
                    InkWell(
                      onTap: () => onAccountTap(accounts[i]),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 44),
                        alignment: AlignmentDirectional.centerStart,
                        padding: const EdgeInsets.symmetric(
                          horizontal: SureSpacing.lg,
                          vertical: SureSpacing.md,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                accounts[i].name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.bodyMedium?.copyWith(
                                  fontWeight: SureTokens.weightMedium,
                                ),
                              ),
                            ),
                            const SizedBox(width: SureSpacing.md),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  MoneyMasker.mask(
                                    displayBalance(context, accounts[i]),
                                    hidden: hidden,
                                  ),
                                  style: SureMoney.tabular(
                                    theme.titleSmall?.copyWith(
                                      fontWeight: SureTokens.weightMedium,
                                    ),
                                  ),
                                ),
                                if (displayBalanceDate(context, accounts[i])
                                    case final String date)
                                  Text(date, style: theme.bodySmall),
                              ],
                            ),
                            const SizedBox(width: SureSpacing.xs),
                            SureIcon(
                              SureIcons.chevronRight,
                              size: 16,
                              color: palette.textSubdued,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}
