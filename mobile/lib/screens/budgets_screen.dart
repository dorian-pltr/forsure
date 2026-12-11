import '../widgets/sure_refresh_scroll_view.dart';
import '../widgets/sure_status.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/budget.dart';
import '../providers/auth_provider.dart';
import '../providers/budgets_provider.dart';
import '../providers/privacy_provider.dart';
import '../services/cache_repository.dart';
import '../services/connectivity_service.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../widgets/budget_category_row.dart';
import '../widgets/budget_summary_card.dart';
import '../widgets/sure_app_bar_title.dart';
import '../widgets/sure_card.dart';
import '../widgets/sure_filter.dart';
import 'budget_category_transactions_screen.dart';
import 'finance_activity_screen.dart';

/// Monthly budget overview, matching the web Budgets page: month navigation,
/// budgeted / actual / remaining totals and a progress bar per category, with
/// subcategories nested under their parent. Tapping a category opens its
/// transactions for that budget period. Read-only: budgets are edited on web.
class BudgetsScreen extends StatefulWidget {
  const BudgetsScreen({
    super.key,
    this.provider,
    this.accessTokenLoader,
    this.appBarActions = const [],
  });

  final List<Widget> appBarActions;

  /// Injected for tests; otherwise the screen owns its provider.
  final BudgetsProvider? provider;

  /// Injected for tests; defaults to [AuthProvider.getValidAccessToken].
  final Future<String?> Function()? accessTokenLoader;

  @override
  State<BudgetsScreen> createState() => BudgetsScreenState();
}

enum _CategoryFilter { all, overBudget }

class BudgetsScreenState extends State<BudgetsScreen> {
  static const _staleAfter = CacheTtls.budgets;
  late final BudgetsProvider _provider;
  late final bool _ownsProvider;
  _CategoryFilter _filter = _CategoryFilter.all;
  final Set<String> _collapsedParents = {};
  bool _isRefreshing = false;
  int _loadRevision = 0;
  DateTime? _lastLoadedAt;

  @override
  void initState() {
    super.initState();
    _ownsProvider = widget.provider == null;
    _provider = widget.provider ??
        BudgetsProvider(
          isOffline: () {
            if (!mounted) return false;
            try {
              return context.read<ConnectivityService>().isOffline;
            } on ProviderNotFoundException {
              return false;
            }
          },
        );
    CacheRepository.instance.addInvalidationListener(_onCacheInvalidated);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    CacheRepository.instance.removeInvalidationListener(_onCacheInvalidated);
    if (_ownsProvider) _provider.dispose();
    super.dispose();
  }

  void _onCacheInvalidated(Set<String> tags) {
    if (tags.contains(CacheTags.budgets) ||
        tags.contains(CacheTags.transactions)) {
      _lastLoadedAt = null;
    }
  }

  Future<String?> _accessToken() {
    final loader = widget.accessTokenLoader;
    if (loader != null) return loader();
    return context.read<AuthProvider>().getValidAccessToken();
  }

  Future<void> refreshIfStale({bool force = false}) async {
    if (_isRefreshing) return;
    if (force ||
        _lastLoadedAt == null ||
        DateTime.now().difference(_lastLoadedAt!) > _staleAfter) {
      await _load(forceRefresh: true, pullToRefresh: false);
    }
  }

  Future<void> _load({
    bool forceRefresh = false,
    bool pullToRefresh = false,
  }) async {
    final revision = ++_loadRevision;
    if (pullToRefresh && mounted) setState(() => _isRefreshing = true);
    try {
      final pendingToken = _accessToken();
      await _provider.hydrateLocal();
      final token = await pendingToken;
      if (!mounted || revision != _loadRevision) return;
      if (token == null && widget.accessTokenLoader != null) {
        _provider.markUnauthorized();
        return;
      }
      await _provider.loadMonth(accessToken: token, forceRefresh: forceRefresh);
      if (mounted && revision == _loadRevision && _provider.hasLoadedMonth) {
        _lastLoadedAt = _provider.lastUpdatedAt ?? DateTime.now();
      }
    } finally {
      if (mounted && pullToRefresh) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  void _changeMonth(VoidCallback change) {
    change();
    setState(() => _filter = _CategoryFilter.all);
    _load();
  }

  Future<void> _selectBudget(String budgetId) async {
    final token = await _accessToken();
    if (!mounted) return;
    if (token == null) {
      _provider.markUnauthorized();
      return;
    }
    setState(() => _filter = _CategoryFilter.all);
    await _provider.selectBudget(accessToken: token, budgetId: budgetId);
  }

  Future<void> _openCategory(
      Budget budget, BudgetCategory bc, List<String> ids) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BudgetCategoryTransactionsScreen(
          title: bc.name,
          periodLabel: _periodLabel(context, budget.startDate, budget),
          categoryIds: ids,
          startDate: budget.startDate,
          endDate: budget.endDate,
          accessTokenLoader: widget.accessTokenLoader,
        ),
      ),
    );
    if (mounted) await refreshIfStale();
  }

  static String _periodLabel(BuildContext context, DateTime month, Budget? b) {
    final locale = AppLocalizations.of(context).localeName;
    final first = b?.startDate ?? month;
    final last = b?.endDate;
    final monthEnd = DateTime(first.year, first.month + 1, 0);
    if (last == null ||
        (first.day == 1 && DateUtils.isSameDay(last, monthEnd))) {
      final label = DateFormat.yMMMM(locale).format(first);
      return '${label[0].toUpperCase()}${label.substring(1)}';
    }
    final format = DateFormat.yMMMd(locale);
    return '${format.format(first)} – ${format.format(last)}';
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<BudgetsProvider>.value(
      value: _provider,
      child: Consumer<BudgetsProvider>(
        builder: (context, provider, _) => _buildScaffold(context, provider),
      ),
    );
  }

  Widget _buildScaffold(BuildContext context, BudgetsProvider provider) {
    final l = AppLocalizations.of(context);
    final hideAmounts = context.watch<PrivacyProvider>().hidden;

    return Scaffold(
      appBar: AppBar(
        title: SureAppBarTitle(
          title: l.budgetsTitle,
          updatedAt: provider.lastUpdatedAt ?? _lastLoadedAt,
          isRefreshing: provider.isLoading || _isRefreshing,
          showRefreshSpinner: !_isRefreshing && provider.hasLoadedMonth,
          refreshingLabel: provider.hasLoadedMonth ? null : l.loadingState,
          isStale: provider.showingCachedWhileOffline || provider.refreshFailed,
          refreshFailed:
              provider.refreshFailed || provider.showingCachedWhileOffline,
          onRetry: provider.refreshFailed || provider.showingCachedWhileOffline
              ? () => _load(forceRefresh: true)
              : null,
        ),
        centerTitle: widget.appBarActions.isEmpty ? null : false,
        actions: [
          IconButton(
              icon: const Icon(Icons.event_repeat),
              tooltip: l.billsDue,
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => FinanceActivityScreen(
                          kind: ActivityKind.bills, month: provider.month)))),
          ...widget.appBarActions
        ],
      ),
      body: SureRefreshScrollView(
        onRefresh: () => _load(forceRefresh: true, pullToRefresh: true),
        slivers: [
          SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              sliver: SliverToBoxAdapter(
                  child: _buildMonthHeader(context, provider))),
          if (provider.budget == null)
            SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: _buildBody(context, provider, hideAmounts))))
          else
            SliverPadding(
                padding: EdgeInsets.fromLTRB(16, 0, 16,
                    SureSpacing.huge + MediaQuery.paddingOf(context).bottom),
                sliver: SliverList.list(
                    children: _buildBody(context, provider, hideAmounts))),
        ],
      ),
    );
  }

  Widget _buildMonthHeader(BuildContext context, BudgetsProvider provider) {
    final l = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_left),
          tooltip: l.budgetsPreviousMonth,
          onPressed: () => _changeMonth(provider.previousMonth),
        ),
        Expanded(
          child: Text(
            _periodLabel(context, provider.month, provider.budget),
            textAlign: TextAlign.center,
            style: textTheme.titleMedium,
          ),
        ),
        IconButton(
          icon: const Icon(Icons.chevron_right),
          tooltip: l.budgetsNextMonth,
          onPressed: provider.canGoNext
              ? () => _changeMonth(provider.nextMonth)
              : null,
        ),
      ],
    );
  }

  List<Widget> _buildBody(
    BuildContext context,
    BudgetsProvider provider,
    bool hideAmounts,
  ) {
    final l = AppLocalizations.of(context);
    if (provider.isLoading && !provider.hasLoadedMonth) {
      return _isRefreshing ? const [SizedBox.shrink()] : const [SureLoading()];
    }

    // A failed refresh keeps the month already loaded on screen (with a
    // banner), like the offline path; only a month never loaded gets the
    // full-screen error.
    switch (provider.refreshFailed ? null : provider.error) {
      case BudgetsLoadError.offline:
        return [
          SureStatus.loadError(
            detail: l.connectivityOffline,
            onRetry: () => _load(forceRefresh: true),
          ),
        ];
      case BudgetsLoadError.unauthorized:
        return [
          SureStatus(title: l.budgetsSessionExpired, icon: Icons.lock_outline)
        ];
      case BudgetsLoadError.failed:
        return [SureStatus.loadError(onRetry: () => _load(forceRefresh: true))];
      case null:
        break;
    }

    if (!provider.hasLoadedMonth) return const [];

    final budget = provider.budget;
    if (budget == null) {
      final locale = Localizations.localeOf(context).toString();
      return [
        _message(
          context,
          icon: Icons.pie_chart_outline,
          title: l.budgetsNoBudgetTitle(
            DateFormat.yMMMM(locale).format(provider.month),
          ),
          body: l.budgetsNoBudgetMessage,
        ),
      ];
    }

    final widgets = <Widget>[];

    if (provider.monthBudgets.length > 1) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: SureSpacing.lg),
          child: Wrap(
            spacing: SureSpacing.md,
            runSpacing: SureSpacing.md,
            children: [
              for (var i = 0; i < provider.monthBudgets.length; i++)
                SureFilter<void>(
                  icon: Icons.pie_chart_outline,
                  title: l.budgetsBudgetNumber(i + 1),
                  selected: provider.monthBudgets[i].id == budget.id,
                  onSelected: (_) => _selectBudget(provider.monthBudgets[i].id),
                ),
            ],
          ),
        ),
      );
    }

    widgets.add(BudgetSummaryCard(
      budget: budget,
      hideAmounts: hideAmounts,
      isLoading: provider.isLoading && !_isRefreshing,
    ));

    if (!budget.initialized) {
      widgets.add(const SizedBox(height: SureSpacing.lg));
      widgets.add(
        _message(
          context,
          icon: Icons.tune,
          title: null,
          body: l.budgetsNotSetUpMessage,
        ),
      );
    }

    widgets.addAll(_buildCategories(context, provider, budget, hideAmounts));
    return widgets;
  }

  List<Widget> _buildCategories(
    BuildContext context,
    BudgetsProvider provider,
    Budget budget,
    bool hideAmounts,
  ) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final groups = provider.visibleGroups;
    final overCount = provider.overBudgetCount;
    final filter = overCount == 0 ? _CategoryFilter.all : _filter;

    final cards = <Widget>[];
    for (final group in groups) {
      final showParent = filter == _CategoryFilter.overBudget
          ? group.parent.isOverBudget
          : (provider.showsAllCategories || group.parent.isVisible);
      final visibleChildren = filter == _CategoryFilter.overBudget
          ? group.children.where((c) => c.isOverBudget).toList()
          : group.children;
      if (!showParent && visibleChildren.isEmpty) continue;

      final isCollapsed = _collapsedParents.contains(group.parent.id);
      cards.add(
        SureCard(
          margin: const EdgeInsets.only(bottom: SureSpacing.md),
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showParent)
                BudgetCategoryRow(
                  key: ValueKey('budget-category-${group.parent.id}'),
                  budgetCategory: group.parent,
                  hideAmounts: hideAmounts,
                  onTap: () =>
                      _openCategory(budget, group.parent, group.categoryIds),
                  trailingAction: visibleChildren.isEmpty
                      ? null
                      : InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => setState(() {
                            if (isCollapsed) {
                              _collapsedParents.remove(group.parent.id);
                            } else {
                              _collapsedParents.add(group.parent.id);
                            }
                          }),
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: Icon(
                              isCollapsed
                                  ? Icons.keyboard_arrow_down
                                  : Icons.keyboard_arrow_up,
                              size: 18,
                              color: palette.textSubdued,
                            ),
                          ),
                        ),
                ),
              if (visibleChildren.isNotEmpty && (!showParent || !isCollapsed))
                Container(
                  margin: showParent
                      ? const EdgeInsets.fromLTRB(12, 0, 12, 12)
                      : EdgeInsets.zero,
                  decoration: showParent
                      ? BoxDecoration(
                          color: palette.surfaceInset,
                          borderRadius: BorderRadius.circular(10),
                        )
                      : null,
                  clipBehavior: showParent ? Clip.antiAlias : Clip.none,
                  child: Column(
                    children: [
                      for (var i = 0; i < visibleChildren.length; i++) ...[
                        if (i > 0)
                          Divider(height: 1, color: palette.borderSecondary),
                        BudgetCategoryRow(
                          key: ValueKey(
                              'budget-category-${visibleChildren[i].id}'),
                          budgetCategory: visibleChildren[i],
                          hideAmounts: hideAmounts,
                          indented: showParent,
                          onTap: () => _openCategory(
                            budget,
                            visibleChildren[i],
                            [visibleChildren[i].category.id],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return [
      const SizedBox(height: SureSpacing.xxxl),
      Padding(
        padding: const EdgeInsets.only(bottom: SureSpacing.md),
        child: Text(
          l.budgetsCategoriesTitle,
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
      if (overCount > 0)
        Padding(
          padding: const EdgeInsets.only(bottom: SureSpacing.lg),
          child: Wrap(
            spacing: SureSpacing.sm,
            runSpacing: SureSpacing.sm,
            children: [
              for (final (category, label, icon) in [
                (_CategoryFilter.all, l.commonAll, Icons.category_outlined),
                (
                  _CategoryFilter.overBudget,
                  l.budgetsFilterOverBudget(overCount),
                  Icons.warning_amber_outlined
                ),
              ])
                SureFilter<void>(
                  title: l.budgetsCategoriesTitle,
                  label: label,
                  icon: icon,
                  selected: filter == category,
                  onSelected: (_) => setState(() => _filter = category),
                ),
            ],
          ),
        ),
      if (cards.isEmpty)
        _message(
          context,
          icon: Icons.category_outlined,
          title: null,
          body: l.budgetsNoCategories,
        )
      else
        ...cards,
    ];
  }

  Widget _message(
    BuildContext context, {
    required IconData icon,
    required String? title,
    String? body,
    VoidCallback? onRetry,
  }) {
    return SureStatus(icon: icon, title: title, detail: body, onRetry: onRetry);
  }
}
