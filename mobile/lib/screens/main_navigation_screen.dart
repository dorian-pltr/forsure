import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../providers/accounts_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/privacy_provider.dart';
import '../services/cache_repository.dart';
import '../theme/sure_colors.dart';
import '../widgets/sure_app_bar_title.dart';
import '../widgets/sure_logo.dart';
import '../widgets/sure_ios_tab_bar.dart';
import 'budgets_screen.dart';
import 'chat_list_screen.dart';
import 'dashboard_screen.dart';
import 'intro_screen.dart';
import 'investments_screen.dart';
import 'more_screen.dart';
import 'recent_transactions_screen.dart';
import 'settings_screen.dart';

enum _Tab { home, transactions, invest, budgets, more, intro, assistant }

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen>
    with WidgetsBindingObserver {
  final _dashboardKey = GlobalKey<DashboardScreenState>();
  final _investmentsKey = GlobalKey<InvestmentsScreenState>();
  final _transactionsKey = GlobalKey<RecentTransactionsScreenState>();
  final _budgetsKey = GlobalKey<BudgetsScreenState>();
  final _visitedTabs = <_Tab>{};
  _Tab? _selectedTab;
  bool _settingsOpen = false;
  bool _floatingTabs = false;
  DateTime? _pausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final user = context.read<AuthProvider>().user;
    CacheRepository.instance.ensureDefaultScope(userId: user?.id);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _pausedAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final paused = _pausedAt;
      _pausedAt = null;
      if (paused != null &&
          DateTime.now().difference(paused) >= const Duration(seconds: 60)) {
        _refreshActiveTabIfStale();
      }
    }
  }

  void _refreshActiveTabIfStale() {
    final tab = _selectedTab ?? _Tab.home;
    switch (tab) {
      case _Tab.home:
        _dashboardKey.currentState?.refreshIfStale();
      case _Tab.transactions:
        _transactionsKey.currentState?.refreshIfStale();
      case _Tab.invest:
        _investmentsKey.currentState?.refreshIfStale();
      case _Tab.budgets:
        _budgetsKey.currentState?.refreshIfStale();
      case _Tab.more:
      case _Tab.intro:
      case _Tab.assistant:
        break;
    }
  }

  void _selectTab(_Tab tab) {
    final alreadyVisited = _visitedTabs.contains(tab);
    setState(() {
      _visitedTabs.add(tab);
      _selectedTab = tab;
      _settingsOpen = false;
    });

    if (tab == _Tab.home) {
      _dashboardKey.currentState?.reloadPreferences();
      if (alreadyVisited) _dashboardKey.currentState?.refreshIfStale();
    } else if (tab == _Tab.transactions && alreadyVisited) {
      _transactionsKey.currentState?.refreshIfStale();
    } else if (tab == _Tab.invest && alreadyVisited) {
      _investmentsKey.currentState?.refreshIfStale();
    } else if (tab == _Tab.budgets && alreadyVisited) {
      _budgetsKey.currentState?.refreshIfStale();
    }
  }

  List<Widget> _topActions(AppLocalizations l) {
    final amountsHidden = context.watch<PrivacyProvider>().hidden;
    return [
      IconButton(
        tooltip: amountsHidden
            ? l.navShowAmounts
            : l.settingsPrivacyHideAmountsLabel,
        icon: Icon(amountsHidden
            ? Icons.visibility_off_outlined
            : Icons.visibility_outlined),
        onPressed: () => context.read<PrivacyProvider>().toggle(),
      ),
      if (!_settingsOpen)
        IconButton(
          tooltip: l.navSettings,
          icon: const Icon(Icons.settings_outlined),
          onPressed: () => setState(() => _settingsOpen = true),
        ),
    ];
  }

  bool _isTabMounted(_Tab tab, _Tab selectedTab, _Tab firstTab) {
    return tab == firstTab || _visitedTabs.contains(tab);
  }

  Widget _screenFor(_Tab tab, bool assistantEnabled, List<Widget> actions) {
    return switch (tab) {
      _Tab.home => DashboardScreen(
          key: _dashboardKey, onInvest: () => _selectTab(_Tab.invest)),
      _Tab.invest =>
        InvestmentsScreen(key: _investmentsKey, appBarActions: actions),
      _Tab.transactions => RecentTransactionsScreen(
          key: _transactionsKey, appBarActions: actions),
      _Tab.budgets => BudgetsScreen(key: _budgetsKey, appBarActions: actions),
      _Tab.more => MoreScreen(assistantEnabled: assistantEnabled),
      _Tab.intro => IntroScreen(
          onStartChat:
              assistantEnabled ? () => _selectTab(_Tab.assistant) : null,
        ),
      _Tab.assistant => const ChatListScreen(),
    };
  }

  NavigationDestination _destinationFor(_Tab tab, AppLocalizations l) {
    final (label, icon, activeIcon) = switch (tab) {
      _Tab.invest => (l.navInvest, Icons.show_chart_outlined, Icons.show_chart),
      _Tab.home => (l.navHome, Icons.home_outlined, Icons.home),
      _Tab.transactions => (
          l.navActivity,
          Icons.receipt_long_outlined,
          Icons.receipt_long
        ),
      _Tab.budgets => (
          l.budgetsTitle,
          Icons.pie_chart_outline,
          Icons.pie_chart
        ),
      _Tab.more => (l.navMore, Icons.more_horiz, Icons.more_horiz),
      _Tab.intro => (
          l.navIntro,
          Icons.auto_awesome_outlined,
          Icons.auto_awesome
        ),
      _Tab.assistant => (
          l.navAssistant,
          Icons.chat_bubble_outline,
          Icons.chat_bubble
        ),
    };
    return NavigationDestination(
      icon: Icon(icon),
      selectedIcon: Icon(activeIcon),
      label: label,
      tooltip: tab == _Tab.transactions ? l.navTransactions : label,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final auth = context.watch<AuthProvider>();
    final actions = _topActions(l);
    final palette = SureColors.of(context).palette;
    final tabs = auth.isIntroLayout
        ? [_Tab.intro, if (auth.aiEnabled) _Tab.assistant]
        : const [
            _Tab.home,
            _Tab.transactions,
            _Tab.invest,
            _Tab.budgets,
            _Tab.more
          ];
    final selectedTab =
        tabs.contains(_selectedTab) ? _selectedTab! : tabs.first;
    final selectedIndex = tabs.indexOf(selectedTab);
    final hasScreenAppBar = selectedTab == _Tab.transactions ||
        selectedTab == _Tab.invest ||
        selectedTab == _Tab.budgets;

    return Scaffold(
      extendBody: tabs.length > 1 && _floatingTabs,
      appBar: _settingsOpen
          ? AppBar(
              leading: BackButton(onPressed: () => _selectTab(selectedTab)),
              title: Text(l.navSettings),
              actions: actions,
            )
          : hasScreenAppBar
              ? null
              : AppBar(
                  automaticallyImplyLeading: false,
                  centerTitle: false,
                  title: selectedTab == _Tab.home
                      ? Consumer<AccountsProvider>(
                          builder: (_, accounts, __) => SureAppBarTitle(
                            title: l.navHome,
                            updatedAt: accounts.lastUpdatedAt,
                            isRefreshing: accounts.isLoading,
                            refreshingLabel: accounts.isInitializing &&
                                    accounts.accounts.isEmpty
                                ? (l.localeName.startsWith('fr')
                                    ? 'Chargement…'
                                    : 'Loading…')
                                : null,
                            isStale: accounts.isBalanceSheetStale,
                            errorText: (accounts.isBalanceSheetStale || accounts.errorMessage != null) &&
                                    accounts.accounts.isNotEmpty
                                ? (l.localeName.startsWith('fr')
                                    ? 'Actualisation impossible · Réessayer'
                                    : 'Refresh failed · Try Again')
                                : null,
                            onRetry: (accounts.isBalanceSheetStale || accounts.errorMessage != null) &&
                                    accounts.accounts.isNotEmpty
                                ? () => _dashboardKey.currentState
                                    ?.refreshIfStale()
                                : null,
                          ),
                        )
                      : selectedTab == _Tab.more
                          ? Text(l.navMore)
                          : const SizedBox(
                              width: 40, height: 40, child: SureLogo()),
                  actions: actions,
                ),
      body: IndexedStack(
        index: _settingsOpen ? tabs.length : selectedIndex,
        children: [
          for (final tab in tabs)
            TickerMode(
              key: ValueKey(tab),
              enabled: !_settingsOpen && tab == selectedTab,
              child: _isTabMounted(tab, selectedTab, tabs.first)
                  ? _screenFor(tab, auth.aiEnabled, actions)
                  : const SizedBox.shrink(),
            ),
          if (_settingsOpen) const SettingsScreen(),
        ],
      ),
      bottomNavigationBar: tabs.length < 2
          ? null
          : SureIosTabBar(
              labels: [
                  for (final tab in tabs) _destinationFor(tab, l).label
                ],
              symbols: [
                  for (final tab in tabs)
                    switch (tab) {
                      _Tab.home => 'house',
                      _Tab.transactions => 'list.bullet.rectangle',
                      _Tab.invest => 'chart.line.uptrend.xyaxis',
                      _Tab.budgets => 'chart.pie',
                      _Tab.more => 'ellipsis',
                      _Tab.intro => 'sparkles',
                      _Tab.assistant => 'bubble.left',
                    }
                ],
              selected: selectedIndex,
              onFloatingChanged: (value) =>
                  setState(() => _floatingTabs = value),
              onChanged: (i) => _selectTab(tabs[i]),
              fallback: DecoratedBox(
                decoration: BoxDecoration(
                  border:
                      Border(top: BorderSide(color: palette.borderSecondary)),
                ),
                child: Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: NavigationBar(
                    height: 64,
                    elevation: 0,
                    backgroundColor: palette.container,
                    indicatorColor: palette.surfaceInset,
                    labelBehavior:
                        NavigationDestinationLabelBehavior.alwaysShow,
                    selectedIndex: selectedIndex,
                    onDestinationSelected: (index) => _selectTab(tabs[index]),
                    destinations: [
                      for (final tab in tabs) _destinationFor(tab, l)
                    ],
                  ),
                ),
              )),
    );
  }
}
