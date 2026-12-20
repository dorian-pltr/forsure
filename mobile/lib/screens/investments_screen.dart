import 'dart:convert';
import '../widgets/sure_refresh_scroll_view.dart';
import '../widgets/sure_status.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import '../models/portfolio_history.dart';
import '../models/scenario_set.dart';
import '../services/portfolio_report.dart';
import '../widgets/cash_flow_donut_chart.dart';
import '../widgets/portfolio_curve.dart';
import '../widgets/portfolio_history_sheet.dart';
import '../widgets/position_market_panel.dart';
import '../widgets/sure_time_series_chart.dart';
import '../providers/auth_provider.dart';
import '../providers/privacy_provider.dart';
import '../models/account.dart';
import '../models/account_holding.dart';
import '../services/api_config.dart';
import '../services/cache_repository.dart';
import '../services/forsure_state_sync.dart';
import '../services/investments_service.dart';
import '../services/rebalancing_engine.dart';
import '../theme/sure_spacing.dart';
import '../utils/money_masker.dart';
import '../utils/finance_display.dart';

import '../widgets/sure_card.dart';
import '../widgets/sure_app_bar_title.dart';
import '../widgets/sure_gain_badge.dart';
import '../widgets/sure_list_group.dart';
import '../widgets/sure_icon.dart';
import '../widgets/sure_filter.dart';
import '../widgets/sure_chart_periods.dart';
import '../theme/sure_colors.dart';
import '../widgets/money_text.dart';
import '../widgets/sure_segmented_control.dart';
import 'allocation_targets_screen.dart';
import 'fee_analyzer_screen.dart';
import 'projections_screen.dart';

enum _View { positions, allocation, performance }

enum _Grouping { security, wallet, type }

enum _InvestTool { projections, fees }

typedef _AllocationItem = ({
  String label,
  String ticker,
  double value,
  List<HoldingLot> lots,
});

class InvestmentsScreen extends StatefulWidget {
  const InvestmentsScreen({super.key, this.service, this.appBarActions});

  final InvestmentsService? service;
  final List<Widget>? appBarActions;

  @override
  State<InvestmentsScreen> createState() => InvestmentsScreenState();
}

class InvestmentsScreenState extends State<InvestmentsScreen> {
  static const _staleAfter = CacheTtls.investmentsPositions;
  static const _positionsCacheKey = 'investments:positions';
  late final _service = widget.service ?? InvestmentsService();
  final _cache = CacheRepository.instance;
  late final _auth = context.read<AuthProvider>();
  late final _preferences = context.read<ForSurePreferences?>();
  late final _targetsKey = _auth.user == null
      ? null
      : 'investment_targets.${ApiConfig.baseUrl}.${_auth.user!.id}';
  late Future<List<InvestmentAccount>> _positions;
  List<InvestmentAccount>? _cachedPositions;
  DateTime? _lastPositionsAt;
  bool _isRefreshing = false;
  bool _pullRefreshing = false;
  Future<void>? _refreshTask;
  bool _isPositionsLoading = false;
  bool _positionsLoadedFromCache = false;
  bool _hasPositionsError = false;
  bool _forceHistoryRefresh = false;
  Future<PortfolioReport>? _history;
  final _recentReports = <(DateTime?, DateTime), PortfolioReport>{};
  final _overlappingReports = <(DateTime?, DateTime)>{};
  final _reportLoadedAt = <(DateTime?, DateTime), DateTime>{};
  final _expandedWallets = <String>{};
  int _revision = 0;
  _Grouping _grouping = _Grouping.security;
  bool _rateCurve = false;
  String? _allocationType;
  bool _includeCash = true;
  String? _performanceWallet;
  String? _performanceType;
  int _sort = 0;
  DateTimeRange? _custom;
  final _targets = <String, double>{};
  _View _view = _View.positions;
  int _period = 0;

  @override
  void initState() {
    super.initState();
    _positions = _loadPositions(reuseFreshCache: true);
    _preferences?.addListener(_applySyncedTargets);
    _targets.addAll(_preferences?.state.targets ?? {});
    _loadTargets();
    _cache.addInvalidationListener(_onCacheInvalidated);
  }

  @override
  void dispose() {
    _preferences?.removeListener(_applySyncedTargets);
    _cache.removeInvalidationListener(_onCacheInvalidated);
    if (widget.service == null) _service.close();
    super.dispose();
  }

  void _onCacheInvalidated(Set<String> tags) {
    if (tags.contains(CacheTags.investments) ||
        tags.contains(CacheTags.accounts)) {
      _lastPositionsAt = null;
    }
  }

  Future<void> _hydratePositionsFromDisk() async {
    if (widget.service != null) return;
    final snap = await _cache.read(_positionsCacheKey, allowExpired: true);
    if (!mounted || snap?.payload is! List) return;
    try {
      final decoded = (snap!.payload as List)
          .whereType<Map>()
          .map((item) {
            final map = Map<String, dynamic>.from(item);
            final account = Account.fromJson(
              Map<String, dynamic>.from(map['account'] as Map),
            );
            final rawPositions = map['positions'];
            final positions = rawPositions is List
                ? rawPositions
                    .whereType<Map>()
                    .map((h) => AccountHolding.fromJson(
                        Map<String, dynamic>.from(h)))
                    .toList()
                : null;
            return InvestmentAccount(account, positions);
          })
          .toList();
      if (_cachedPositions == null) {
        setState(() {
          _cachedPositions = decoded;
          _lastPositionsAt = snap.fetchedAt;
        });
      }
    } catch (_) {
      // Ignore corrupt cache entries; live load will overwrite them.
    }
  }

  Future<void> _persistPositionsToDisk(List<InvestmentAccount> list) async {
    if (widget.service != null) return;
    final encoded = list
        .map((ia) => {
              'account': ia.account.toJson(),
              'positions': ia.positions?.map((h) => h.toJson()).toList(),
            })
        .toList();
    await _cache.write(
      _positionsCacheKey,
      encoded,
      ttl: CacheTtls.investmentsPositions,
      tags: const [CacheTags.investments, CacheTags.accounts],
    );
  }

  Future<String> _token() async {
    final token = await _auth.getValidAccessToken();
    if (token == null) {
      throw const InvestmentLoadException(unauthorized: true);
    }
    return token;
  }

  Future<List<InvestmentAccount>> _loadPositions({
    bool reuseFreshCache = false,
  }) async {
    _isPositionsLoading = true;
    _positionsLoadedFromCache = false;
    _hasPositionsError = false;
    final generation = _cache.generation;
    try {
      if (reuseFreshCache) {
        await _hydratePositionsFromDisk();
        if (!mounted || generation != _cache.generation) {
          throw StateError('Superseded');
        }
        final cached = _cachedPositions;
        final fetchedAt = _lastPositionsAt;
        if (cached != null && fetchedAt != null &&
            DateTime.now().difference(fetchedAt) <= _staleAfter) {
          _positionsLoadedFromCache = true;
          return cached;
        }
      }
      final result = await _service.positions(await _token());
      if (!mounted || generation != _cache.generation) return result;
      final previous = _cachedPositions;
      if (previous != null &&
          InvestmentsService.reportScope(previous) != InvestmentsService.reportScope(result)) {
        _revision++;
        _recentReports.clear();
        _overlappingReports.clear();
        _reportLoadedAt.clear();
        _history = null;
      }
      _cachedPositions = result;
      _lastPositionsAt = DateTime.now();
      unawaited(_persistPositionsToDisk(result));
      return result;
    } catch (_) {
      if (mounted && generation == _cache.generation) _hasPositionsError = true;
      rethrow;
    } finally {
      _isPositionsLoading = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> refreshIfStale({bool force = false}) async {
    if (_isRefreshing) return;
    if (force || _lastPositionsAt == null ||
        DateTime.now().difference(_lastPositionsAt!) > _staleAfter) {
      await _refresh();
    }
  }

  Future<void> _pullToRefresh() async {
    setState(() => _pullRefreshing = true);
    try {
      await _refresh();
    } finally {
      if (mounted) setState(() => _pullRefreshing = false);
    }
  }

  Future<void> _refresh() => _refreshTask ??= _reload().whenComplete(() {
        _refreshTask = null;
      });

  Future<void> _reload() async {
    if (_isPositionsLoading) {
      try {
        final accounts = await _positions;
        if (!_positionsLoadedFromCache && mounted && accounts.isNotEmpty &&
            _view != _View.allocation) {
          final history = _history ?? _loadHistory(accounts);
          setState(() {
            _history = history;
          });
          await history;
        }
      } catch (_) {
        // The current load already reports its error in the layout.
      }
      if (!mounted || !_positionsLoadedFromCache) return;
    }
    _isRefreshing = true;
    final next = _loadPositions();
    setState(() {
      _revision++;
      _forceHistoryRefresh = true;
      _positions = next;
      _history = null;
    });
    try {
      final accounts = await next;
      if (!mounted || accounts.isEmpty || _view == _View.allocation) return;
      final history = _loadHistory(accounts);
      setState(() {
        _history = history;
      });
      await history;
    } catch (_) {
      // The FutureBuilders display the error and the retry action.
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  Future<void> _loadTargets() async {
    final key = _targetsKey;
    if (key == null) return;
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!mounted) return;
      final savedGrouping = preferences.getString('$key.grouping');
      final legacyWallet = preferences.getBool('$key.wallet') ?? false;
      setState(() {
        _grouping = switch (savedGrouping) {
          'wallet' => _Grouping.wallet,
          'type' => _Grouping.type,
          'security' => _Grouping.security,
          _ => legacyWallet ? _Grouping.wallet : _Grouping.security,
        };
        _includeCash = preferences.getBool('$key.cash') ?? true;
      });
      if (_preferences == null) {
        final scenarios = preferences.getString('$key.scenarios');
        final targets = scenarios == null
            ? parseTargetPreferences(preferences.getString(key) ?? '')
            : allocationScenarios(jsonDecode(scenarios)).active?.inputs;
        if (mounted && targets != null) {
          setState(() => _targets.addAll(targets));
        }
      }
    } catch (_) {
      // The positions are independent of this optional personal preference.
    }
  }

  void _applySyncedTargets() {
    if (!mounted) return;
    setState(() {
      _targets
        ..clear()
        ..addAll(_preferences!.state.targets);
    });
  }

  Future<bool> _editTargets({
    required Map<String, String> securities,
    Map<String, double>? currentValues,
  }) async {
    final key = _targetsKey;
    final preferences = _preferences;
    if (key == null && preferences == null) return false;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => AllocationTargetsScreen(
          securities: securities,
          initialTargets: Map.of(_targets),
          currentValues: currentValues,
          preferences: preferences,
          localKey: key,
          onActiveChanged: (targets) {
            if (!mounted) return;
            setState(() {
              _targets
                ..clear()
                ..addAll(targets);
            });
          },
        ),
      ),
    );
    return mounted && _targets.isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final hidden = context.watch<PrivacyProvider>().hidden;
    return FutureBuilder<List<InvestmentAccount>>(
      future: _positions,
      builder: (context, snapshot) {
        final accounts = snapshot.data ?? _cachedPositions;
        final hasAccounts = accounts != null && accounts.isNotEmpty;
        final showsHistory = hasAccounts && _view != _View.allocation;
        if (showsHistory && !(_isRefreshing && _isPositionsLoading)) {
          _history ??= _loadHistory(accounts);
        }
        return FutureBuilder<PortfolioReport>(
          future: showsHistory ? _history : null,
          builder: (context, history) {
            final range = _range();
            final report = _recentReports[range];
            final positionsFailed = _hasPositionsError && hasAccounts;
            final historyLoading = showsHistory &&
                history.connectionState != ConnectionState.done;
            final historyFailed =
                showsHistory && !historyLoading && history.hasError;
            final showRangeError =
                _view == _View.performance && report == null && historyFailed;
            final isPeriodLoading =
                historyLoading && report == null && !_pullRefreshing;
            return Scaffold(
              appBar: AppBar(
                title: SureAppBarTitle(
                  title: l.investmentsTitle,
                  updatedAt: (showsHistory ? _reportLoadedAt[range] : null) ??
                      _lastPositionsAt,
                  isRefreshing: _isRefreshing ||
                      _isPositionsLoading ||
                      historyLoading,
                  showRefreshSpinner: !_pullRefreshing &&
                      hasAccounts &&
                      (_view != _View.performance || report != null),
                  refreshFailed:
                      positionsFailed || (historyFailed && !showRangeError),
                  onRetry: positionsFailed ? _refresh : _retryHistory,
                ),
                actions: [
                  PopupMenuButton<_InvestTool>(
                    tooltip: l.investmentsTools,
                    icon: const Icon(Icons.auto_graph_outlined),
                    onSelected: (value) {
                      if (value == _InvestTool.projections) {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const ProjectionsScreen(),
                          ),
                        );
                      } else if (value == _InvestTool.fees) {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const FeeAnalyzerScreen(),
                          ),
                        );
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: _InvestTool.projections,
                        child: Text(l.projectionsTitle),
                      ),
                      PopupMenuItem(
                        value: _InvestTool.fees,
                        child: Text(l.feesTitle),
                      ),
                    ],
                  ),
                  ...(widget.appBarActions ??
                      [
                        IconButton(
                          tooltip: hidden
                              ? l.navShowAmounts
                              : l.settingsPrivacyHideAmountsLabel,
                          icon: Icon(hidden
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined),
                          onPressed: context.read<PrivacyProvider>().toggle,
                        ),
                      ]),
                ],
              ),
              body: SureRefreshScrollView(
                onRefresh: _pullToRefresh,
                slivers: [
                  if (!hasAccounts)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _pullRefreshing
                          ? const SizedBox.shrink()
                          : _isPositionsLoading
                              ? const SureLoading()
                              : snapshot.hasError
                                  ? _error(l, snapshot.error, _refresh)
                                  : SureStatus(
                                      title: l.investmentsNoAccounts,
                                      icon:
                                          Icons.account_balance_wallet_outlined,
                                    ),
                    )
                  else ...[
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(SureSpacing.xl,
                            SureSpacing.sm, SureSpacing.xl, SureSpacing.lg),
                        child: _viewSelector(l),
                      ),
                    ),
                    if (_view == _View.positions)
                      SliverToBoxAdapter(child: _positionControls(l)),
                    SliverPadding(
                      padding: _scrollPadding(
                        SureSpacing.xl,
                        top: _view == _View.positions ? SureSpacing.xl : 0,
                      ),
                      sliver: SliverList.list(
                        children: switch (_view) {
                          _View.allocation =>
                            _allocation(accounts, l, hidden, report),
                          _View.positions => _positionList(
                              accounts, l, hidden, report,
                              isLoading: isPeriodLoading),
                          _View.performance => _performanceView(
                              accounts, l, hidden, report,
                              status: showRangeError
                                  ? _error(l, history.error, _retryHistory)
                                  : isPeriodLoading
                                      ? const SureLoading()
                                      : null),
                        },
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  EdgeInsets _scrollPadding(double inset, {double? top}) => EdgeInsets.fromLTRB(
      inset, top ?? inset, inset, inset + MediaQuery.paddingOf(context).bottom);

  Widget _viewSelector(AppLocalizations l) {
    final tabs = [
      (_View.positions, l.investmentsPositions, l.investmentsPositionsShort),
      (_View.allocation, l.investmentsAllocation, l.investmentsAllocationShort),
      (_View.performance, l.investmentsPerformance, l.investmentsPerformanceShort),
    ];
    return LayoutBuilder(builder: (context, box) {
      final theme = Theme.of(context).textTheme;
      final scaler = MediaQuery.textScalerOf(context);
      final cellWidth = (box.maxWidth - 8) / tabs.length;

      bool fits(String label, TextStyle? style, double padding) {
        final painter = TextPainter(
          text: TextSpan(
            text: label,
            style: style?.copyWith(fontWeight: FontWeight.w600),
          ),
          textScaler: scaler,
          textDirection: Directionality.of(context),
        )..layout();
        final withinCell = painter.width + padding * 2 <= cellWidth;
        painter.dispose();
        return withinCell;
      }

      final compact = tabs.any(
        (tab) => !fits(tab.$2, theme.labelLarge, SureSpacing.md),
      );
      return SureSegmentedControl<_View>(
        selected: _view,
        segments: [
          for (final (view, label, shortLabel) in tabs)
            if (compact && !fits(label, theme.labelMedium, SureSpacing.xs))
              SureSegment(value: view, label: shortLabel, tooltip: label)
            else
              SureSegment(value: view, label: label),
        ],
        compact: compact,
        wrapLabels: compact,
        onChanged: (view) => setState(() => _view = view),
      );
    });
  }

  (DateTime?, DateTime) _range() {
    final today = dayOf(DateTime.now());
    DateTime back(int months) {
      final last = DateTime.utc(today.year, today.month - months + 1, 0).day;
      return DateTime.utc(
              today.year, today.month - months, today.day.clamp(1, last))
          .add(const Duration(days: 1));
    }

    return switch (_period) {
      6 => (today, today),
      7 => (today.subtract(const Duration(days: 6)), today),
      0 => (back(1), today),
      1 => (back(3), today),
      2 => (DateTime.utc(today.year), today),
      3 => (back(12), today),
      4 => (null, today),
      5 => (dayOf(_custom!.start), dayOf(_custom!.end)),
      _ => (DateTime.utc(_period), DateTime.utc(_period, 12, 31))
    };
  }

  void _retryHistory() {
    setState(() {
      _revision++;
      _forceHistoryRefresh = true;
      _history = null;
    });
  }

  void _rememberReport((DateTime?, DateTime) range, PortfolioReport report,
      DateTime fetchedAt, {bool overlap = false}) {
    if (!_recentReports.containsKey(range) && _recentReports.length >= 6) {
      final oldest = _recentReports.keys.first;
      _recentReports.remove(oldest);
      _reportLoadedAt.remove(oldest);
      _overlappingReports.remove(oldest);
    }
    _recentReports[range] = report;
    if (overlap) {
      _overlappingReports.add(range);
    } else {
      _overlappingReports.remove(range);
    }
    _reportLoadedAt[range] = fetchedAt;
  }

  Future<PortfolioReport> _loadHistory(List<InvestmentAccount> wallets) async {
    final range = _range();
    final forceRefresh = _forceHistoryRefresh;
    _forceHistoryRefresh = false;
    final revision = _revision;
    final generation = _cache.generation;
    bool isCurrent() =>
        mounted && revision == _revision && generation == _cache.generation;
    final inMemory = _recentReports[range];
    final loadedAt = _reportLoadedAt[range];
    if (!forceRefresh && inMemory != null && loadedAt != null &&
        !_overlappingReports.contains(range) &&
        DateTime.now().difference(loadedAt) <= CacheTtls.investmentsReport) {
      return inMemory;
    }
    if (inMemory == null) {
      final disk = await _service.readCachedReport(wallets, range.$1, range.$2);
      if (!isCurrent()) throw StateError('Superseded');
      if (disk != null) {
        setState(() =>
            _rememberReport(range, disk.report, disk.snapshot.fetchedAt));
        if (!forceRefresh && disk.snapshot.isFreshAt(DateTime.now())) {
          return disk.report;
        }
      } else {
        final overlap =
            await _service.readCachedOverlap(wallets, range.$1, range.$2);
        if (!isCurrent()) throw StateError('Superseded');
        if (overlap != null) {
          setState(() => _rememberReport(range, overlap.report,
              overlap.snapshot.fetchedAt, overlap: true));
        }
      }
    }
    final token = await _token();
    if (!isCurrent()) throw StateError('Superseded');
    final report = await _service.report(
        wallets, token, range.$1, range.$2, cancelled: () => !isCurrent());
    if (isCurrent()) {
      _rememberReport(range, report, DateTime.now());
    }
    return report;
  }

  Future<void> _selectPeriod(int? p) async {
    if (p == null) return;
    if (p == 5) {
      final dates = await showDateRangePicker(
          context: context,
          firstDate: DateTime(1900),
          lastDate: DateTime.now(),
          initialDateRange: _custom);
      if (dates == null || !mounted) return;
      _custom = dates;
    }
    setState(() {
      _revision++;
      _period = p;
      _history = null;
    });
  }

  Future<void> _group(_Grouping grouping) async {
    setState(() => _grouping = grouping);
    if (_targetsKey != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_targetsKey.grouping', grouping.name);
      await prefs.setBool(
          '$_targetsKey.wallet', grouping == _Grouping.wallet);
    }
  }

  String _accountTypeLabel(AppLocalizations l, String accountType) =>
      switch (accountType) {
        'crypto' => l.cryptoAccountType,
        'investment' => l.investmentType,
        _ => accountType,
      };

  Future<void> _setIncludeCash(bool include) async {
    setState(() => _includeCash = include);
    if (_targetsKey != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('$_targetsKey.cash', include);
    }
  }

  String get _locale => Localizations.localeOf(context).toString();
  String _money(double? value, String c, bool hidden) => value == null
      ? '—'
      : _masked(
          NumberFormat.simpleCurrency(locale: _locale, name: c).format(value),
          hidden);
  String _ratio(double? ratio, bool hidden) => ratio == null
      ? '—'
      : _masked(
          NumberFormat.decimalPercentPattern(locale: _locale, decimalDigits: 2)
              .format(ratio),
          hidden);
  String _apiPrice(String? raw, String currency, bool hidden) {
    final n = moneyValue(raw);
    return n == null
        ? _masked(raw ?? '—', hidden)
        : _masked(displayMoney(context, n, currency), hidden);
  }

  String _date(DateTime d) => DateFormat.yMMMd(_locale).format(d);
  String _shortRange(DateTime start, DateTime end) {
    final format = start.year == end.year
        ? DateFormat.MMMd(_locale)
        : DateFormat.yMMMd(_locale);
    if (start == end) return format.format(end);
    return '${format.format(start)} – ${format.format(end)}';
  }

  Widget _returnBadge(
    PeriodReturn? r,
    String c,
    bool hidden, {
    String? note,
    TextStyle? style,
    TextAlign textAlign = TextAlign.end,
    String emptyText = '—',
  }) {
    final gain = r?.gain;
    return SureGainBadge(
      amount: gain == null ? null : gain / minorScale(c),
      currency: c,
      percent: r?.twr,
      note: note,
      hidden: hidden,
      style: style,
      textAlign: textAlign,
      emptyText: emptyText,
    );
  }

  bool _coversSelectedPeriod(PeriodReturn? result) {
    final (start, end) = _range();
    return result?.coversPeriod(start, end) ?? false;
  }

  String _returnDates(PeriodReturn result) =>
      _shortRange(result.days.first.date, result.days.last.date);

  Widget _positionGroupCard({
    required String title,
    required String? value,
    required String? currency,
    required List<List<ReturnDay>> series,
    required AppLocalizations l,
    required bool hidden,
    required bool expanded,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context).textTheme;
    final palette = SureColors.of(context).palette;
    final full = combineSeriesUnion(series);
    final exact = full.availableReturn;
    final exactNote = exact.hasReturn && !_coversSelectedPeriod(exact)
        ? '${l.performancePartialReturn} · ${_returnDates(exact)}'
        : null;
    double? estimatedRate;
    String? estimateNote;
    if (!_coversSelectedPeriod(full) || !full.hasReturn) {
      final estimate = estimateObservedPortfolioCurve(series);
      if (estimate.length >= 2 &&
          (!exact.hasReturn ||
              estimate.first.day.date.isBefore(exact.days.first.date) ||
              estimate.last.day.date.isAfter(exact.days.last.date))) {
        estimatedRate = estimate.last.rate;
        final coverage = series.any((days) =>
                days.isEmpty || days.first.date.isAfter(full.days.first.date))
            ? l.performanceObservedAccounts
            : l.performancePartialReturn;
        estimateNote =
            '$coverage · ${_shortRange(estimate.first.day.date, estimate.last.day.date)}';
      }
    }

    return SureCard(
      margin: const EdgeInsets.only(bottom: SureSpacing.md),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.titleMedium),
          ),
          if (currency != null && value != null) ...[
            const SizedBox(width: SureSpacing.sm),
            Expanded(
              flex: 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(value,
                      textAlign: TextAlign.end,
                      style: SureMoney.tabular(theme.titleMedium)),
                  if (estimatedRate == null)
                    _returnBadge(exact, currency, hidden,
                        note: exactNote, style: theme.labelMedium)
                  else
                    SureGainBadge(
                      percent: estimatedRate,
                      label: l.chartEstimate,
                      note: estimateNote,
                      hidden: hidden,
                      style: theme.labelMedium,
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(width: 5),
          Icon(expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
              size: 20, color: palette.textSubdued),
        ],
      ),
    );
  }

  Widget _groupingFilter(AppLocalizations l) => SureFilter<_Grouping>.menu(
        title: l.filterGrouping,
        icon: Icons.layers_outlined,
        value: _grouping,
        options: {
          _Grouping.security: l.bySecurity,
          _Grouping.wallet: l.byWallet,
          _Grouping.type: l.byType,
        },
        onChanged: _group,
      );

  Widget _positionControls(AppLocalizations l) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: SureSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            spacing: SureSpacing.sm,
            children: [
              Expanded(child: _groupingFilter(l)),
              if (_grouping == _Grouping.security)
                PopupMenuButton<int>(
                  tooltip: l.filterSort,
                  icon: const Icon(Icons.sort),
                  initialValue: _sort,
                  onSelected: (value) => setState(() => _sort = value),
                  itemBuilder: (_) => [
                    for (final (value, label) in [
                      (0, l.sortValue),
                      (1, l.sortReturn),
                      (2, l.sortWeight),
                    ])
                      CheckedPopupMenuItem(
                        value: value,
                        checked: value == _sort,
                        child: Text(label),
                      ),
                  ],
                ),
            ],
          ),
          _periodShortcuts(l),
        ],
      ),
    );
  }

  Widget _accountTypeFilter(AppLocalizations l, Set<String> types,
          String? selected, ValueChanged<String?> onChanged,
          {String? allLabel}) =>
      SureFilter<String>.menu(
        title: l.filterAccountType,
        label: selected == null ? allLabel : null,
        icon: Icons.category_outlined,
        value: selected ?? '',
        options: {
          '': l.commonAll,
          for (final type in types) type: _accountTypeLabel(l, type),
        },
        onChanged: (type) => onChanged(type.isEmpty ? null : type),
      );

  List<Widget> _positionList(List<InvestmentAccount> wallets,
      AppLocalizations l, bool hidden, PortfolioReport? report,
      {bool isLoading = false}) {
    final groups = groupPositions(wallets);
    final byCurrency = <String, List<MapEntry<PositionKey, PositionGroup>>>{};
    for (final e in groups.entries) {
      (byCurrency[e.key.currency] ??= []).add(e);
    }
    final assets = <Widget>[];
    if (_grouping == _Grouping.wallet) {
      final theme = Theme.of(context).textTheme;
      final palette = SureColors.of(context).palette;
      for (final w in wallets) {
        final c = w.account.currency;
        final days = report?.wallets[(account: w.account.id, currency: c)];
        final expanded = _expandedWallets.contains(w.account.id);
        assets.add(_positionGroupCard(
            title: w.account.name,
            value: _masked(displayBalance(context, w.account), hidden),
            currency: c,
            series: [if (days != null) days],
            l: l,
            hidden: hidden,
            expanded: expanded,
            onTap: () => setState(() {
                  if (expanded) {
                    _expandedWallets.remove(w.account.id);
                  } else {
                    _expandedWallets.add(w.account.id);
                  }
                })));
        if (expanded) {
          assets.add(Padding(
              padding: const EdgeInsets.only(
                  left: SureSpacing.lg, bottom: SureSpacing.md),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (w.account.cashBalance != null)
                      SureCard(
                          margin: const EdgeInsets.only(bottom: SureSpacing.md),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          child: Row(children: [
                            Expanded(
                                child: Text(l.brokerCash,
                                    style: theme.bodyMedium?.copyWith(
                                        color: palette.textSecondary))),
                            Text(_apiPrice(w.account.cashBalance, c, hidden),
                                style: SureMoney.tabular(theme.titleSmall)),
                          ])),
                    if (w.positions == null)
                      Padding(
                          padding: const EdgeInsets.symmetric(
                              vertical: SureSpacing.md),
                          child: Text(l.investmentsUnavailable))
                    else if (w.positions!.isEmpty)
                      Padding(
                          padding: const EdgeInsets.symmetric(
                              vertical: SureSpacing.md),
                          child: Text(l.investmentsNoPositions))
                    else
                      for (final e in groupPositions([w]).entries)
                        _positionTile(e, l, hidden, report, wallet: w),
                  ])));
        }
      }
    } else if (_grouping == _Grouping.type) {
      final walletsByType = <String, List<InvestmentAccount>>{};
      for (final w in wallets) {
        (walletsByType[w.account.accountType] ??= []).add(w);
      }
      for (final entry in walletsByType.entries) {
        final typeKey = entry.key;
        final typeWallets = entry.value;
        final typePositions = groupPositions(typeWallets);
        final currencies = {
          for (final w in typeWallets) w.account.currency,
          for (final p in typePositions.keys) p.currency,
        };
        final singleCurrency = currencies.length == 1 ? currencies.single : null;
        final subtotal = singleCurrency == null
            ? null
            : _positionsValue(
                typeWallets,
                typePositions.entries
                    .where((p) => p.key.currency == singleCurrency)
                    .map((p) => p.value),
              );
        final series = singleCurrency == null
            ? <List<ReturnDay>>[]
            : [
                for (final w in typeWallets)
                  report?.wallets[(
                        account: w.account.id,
                        currency: singleCurrency
                      )] ??
                      [],
              ];
        final expandedKey = 'type:$typeKey';
        final expanded = _expandedWallets.contains(expandedKey);
        assets.add(_positionGroupCard(
          title: _accountTypeLabel(l, typeKey),
          value: singleCurrency == null
              ? null
              : _money(subtotal, singleCurrency, hidden),
          currency: singleCurrency,
          series: series,
          l: l,
          hidden: hidden,
          expanded: expanded,
          onTap: () => setState(() {
            if (expanded) {
              _expandedWallets.remove(expandedKey);
            } else {
              _expandedWallets.add(expandedKey);
            }
          }),
        ));
        if (expanded) {
          final sorted = typePositions.entries.toList()
            ..sort((a, b) =>
                (b.value.value ?? double.negativeInfinity)
                    .compareTo(a.value.value ?? double.negativeInfinity));
          assets.add(Padding(
            padding: const EdgeInsets.only(
                left: SureSpacing.lg, bottom: SureSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (sorted.isEmpty)
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: SureSpacing.md),
                    child: Text(l.investmentsNoPositions),
                  )
                else
                  for (final p in sorted)
                    _positionTile(
                      p,
                      l,
                      hidden,
                      report,
                      performance: combineSeriesUnion([
                        for (final lot in p.value.lots)
                          if (report?.positionWallets[(
                            lot.wallet.account.id,
                            p.key
                          )]
                              case final List<ReturnDay> days)
                            days,
                      ]),
                      historyWallets: typeWallets,
                    ),
              ],
            ),
          ));
        }
      }
    } else {
      for (final e in byCurrency.entries) {
        final subtotal = _positionsValue(wallets, e.value.map((p) => p.value));
        assets.add(SureCard(
            margin: const EdgeInsets.only(bottom: 12),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${l.positionValue} · ${e.key}',
                  style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 4),
              Text(_money(subtotal, e.key, hidden),
                  style: SureMoney.tabular(
                      Theme.of(context).textTheme.headlineMedium)),
              if ((!isLoading && !_pullRefreshing) ||
                  report != null ||
                  _period == 4) ...[
                const SizedBox(height: SureSpacing.xs),
                _positionTotalReturn(
                    e.key, e.value, subtotal, report, l, hidden),
              ],
            ])));
        final returns = {
          for (final p in e.value)
            p.key: combineSeriesUnion(report?.securities[p.key] ?? [])
        };
        double score(MapEntry<PositionKey, PositionGroup> p) => _sort == 1
            ? (_period == 4 &&
                    p.value.value != null &&
                    p.value.cost != null &&
                    p.value.cost! > 0
                ? (p.value.value! - p.value.cost!) / p.value.cost!
                : returns[p.key]?.twr ?? double.negativeInfinity)
            : p.value.value ?? double.negativeInfinity;
        e.value.sort((a, b) => score(b).compareTo(score(a)));
        for (final p in e.value) {
          assets.add(_positionTile(p, l, hidden, report,
              performance: returns[p.key],
              weight: subtotal != null &&
                      subtotal > 0 &&
                      p.value.value != null
                  ? p.value.value! / subtotal
                  : null));
        }
      }
      for (final w in wallets.where((w) => w.positions == null)) {
        assets.add(Text('${w.account.name} · ${l.investmentsUnavailable}'));
      }
    }
    if (groups.isEmpty) assets.add(Text(l.investmentsNoPositions));
    return assets;
  }

  double? _positionsValue(
      List<InvestmentAccount> wallets, Iterable<PositionGroup> groups) {
    if (wallets.any((w) => w.positions == null)) return null;
    return PositionGroup.sumComplete(groups.map((group) => group.value));
  }

  Widget _positionTotalReturn(
      String currency,
      List<MapEntry<PositionKey, PositionGroup>> positions,
      double? subtotal,
      PortfolioReport? report,
      AppLocalizations l,
      bool hidden) {
    if (_period == 4) {
      final cost =
          PositionGroup.sumComplete(positions.map((p) => p.value.cost));
      return subtotal != null && cost != null
          ? _unrealizedReturn(subtotal - cost, cost, currency, hidden,
              textAlign: TextAlign.start)
          : _returnBadge(null, currency, hidden,
              textAlign: TextAlign.start, emptyText: l.returnUnavailable);
    }

    final hasHistory = subtotal != null &&
        report != null &&
        positions.every((p) => p.value.lots.every((lot) =>
            report
                .positionWallets[(lot.wallet.account.id, p.key)]?.isNotEmpty ??
            false));
    // Include sold positions in the period result and exclude wallet cash.
    final full = hasHistory
        ? combineSeriesUnion([
            for (final entry in report.securities.entries)
              if (entry.key.currency == currency) ...entry.value,
          ])
        : null;
    final result = full?.availableReturn;
    final hasReturn = result != null && result.hasReturn;
    final partial = hasReturn && !_coversSelectedPeriod(result);
    final badge = _returnBadge(
      hasReturn ? result : null,
      currency,
      hidden,
      textAlign: TextAlign.start,
      emptyText: l.returnUnavailable,
    );
    if (!hasReturn || hidden) return badge;
    final first = result.days.first.date;
    final last = result.days.last.date;
    final from = first.year == last.year
        ? DateFormat.MMMd(_locale).format(first)
        : _date(first);
    final dates = Text(
      first == last ? _date(last) : '$from – ${_date(last)}',
      key: const ValueKey('position-return-dates'),
      style: Theme.of(context).textTheme.bodySmall,
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (partial)
        TextButton(
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            alignment: Alignment.centerLeft,
            foregroundColor: SureColors.of(context).palette.textSecondary,
          ),
          onPressed: () => showDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text(l.periodGain),
              content: Text(l.positionCoverageExplanation),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(l.commonClose),
                ),
              ],
            ),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Flexible(child: dates),
            const SizedBox(width: SureSpacing.xs),
            Icon(Icons.info_outline, size: 16, semanticLabel: l.periodGain),
          ]),
        )
      else ...[
        dates,
        const SizedBox(height: SureSpacing.xs),
      ],
      badge,
    ]);
  }

  Widget _unrealizedReturn(
      double gain, double cost, String currency, bool hidden,
      {TextAlign textAlign = TextAlign.end, TextStyle? style}) {
    final ratio = cost > 0 ? gain / cost : null;
    return SureGainBadge(
      amount: gain,
      currency: currency,
      percent: ratio,
      hidden: hidden,
      textAlign: textAlign,
      style: style,
    );
  }

  Widget _positionTile(MapEntry<PositionKey, PositionGroup> entry,
      AppLocalizations l, bool hidden, PortfolioReport? report,
      {InvestmentAccount? wallet,
      PeriodReturn? performance,
      double? weight,
      List<InvestmentAccount>? historyWallets}) {
    final g = entry.value, c = g.currency;
    final walletData = wallet == null
        ? null
        : report?.positionWallets[(wallet.account.id, entry.key)];
    final r = wallet == null
        ? performance
        : (walletData == null ? null : PeriodReturn(walletData));
    final value = g.value;
    final cost = g.cost;
    final unrealizedVal =
        _period == 4 && value != null && cost != null ? value - cost : null;
    final symbol = g.lots.first.holding.displayTicker;
    final result = r?.availableReturn;
    final hasReturn = result != null && result.hasReturn;
    final quote = hasReturn ? null : report?.quoteFor(entry.key, g);
    final theme = Theme.of(context).textTheme;
    final palette = SureColors.of(context).palette;
    return Semantics(
        button: true,
        child: SureCard(
            key: ValueKey((wallet?.account.id, entry.key)),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            onTap: () => _openPositionDetails(entry, report, wallet,
                historyWallets: historyWallets),
            child: Row(children: [
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      symbol.isEmpty ? l.accountDetailHoldingFallback : symbol,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.titleMedium,
                    ),
                    if (g.quantity case final double quantity)
                      Text(
                        hidden
                            ? MoneyMasker.maskedNumber
                            : displayPositionQuantity(quantity, l.localeName),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.bodySmall?.copyWith(
                          color: palette.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                  flex: 4,
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                    Text(_money(value, c, hidden),
                        textAlign: TextAlign.end,
                        style: SureMoney.tabular(theme.titleMedium)),
                    if (unrealizedVal != null)
                      _unrealizedReturn(unrealizedVal, cost!, c, hidden)
                    else if (hasReturn)
                      _returnBadge(
                        result,
                        c,
                        hidden,
                        note: _coversSelectedPeriod(result)
                            ? null
                            : '${l.performancePartialReturn} · ${_returnDates(result)}',
                        style: theme.labelMedium,
                        emptyText: l.returnUnavailable,
                      )
                    else if (quote != null)
                      SureGainBadge(
                        percent: quote.change,
                        label: l.priceChangeShort,
                        hidden: hidden,
                        style: theme.labelMedium,
                      )
                    else
                      Text(
                        '—',
                        textAlign: TextAlign.end,
                        style: SureMoney.style(context,
                            trend: MoneyTrend.neutral,
                            base: theme.labelMedium),
                      ),
                    Text(
                      _positionDates(g, l),
                      textAlign: TextAlign.end,
                      style: theme.bodySmall?.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                    if (_sort == 2 && weight != null)
                      Text(_ratio(weight, hidden), style: theme.labelSmall)
                  ])),
              const SizedBox(width: 5),
              SureIcon(SureIcons.chevronRight,
                  size: 16, color: palette.textSubdued)
            ])));
  }

  Future<void> _openPositionDetails(
    MapEntry<PositionKey, PositionGroup> entry,
    PortfolioReport? report,
    InvestmentAccount? wallet, {
    List<InvestmentAccount>? historyWallets,
  }) {
    final selectedWallets = wallet == null ? historyWallets : [wallet];
    final wallets = selectedWallets ??
        _cachedPositions ??
        [
          for (final lot in entry.value.lots) lot.wallet,
        ];
    final generation = _cache.generation;
    final today = dayOf(DateTime.now());
    int? selectedDays = 30;
    var range = DateTimeRange(
        start: today.subtract(const Duration(days: 29)), end: today);
    final initialReport = _range() == (range.start, range.end) ? report : null;
    Future<PortfolioReport>? history;
    var visibleOperations = 8;
    var request = 0;

    Future<PortfolioReport> load(BuildContext page, DateTimeRange dates,
        {bool refresh = false}) async {
      final current = ++request;
      bool cancelled() =>
          !mounted ||
          !page.mounted ||
          generation != _cache.generation ||
          request != current;
      final cached =
          await _service.readCachedReport(wallets, dates.start, dates.end);
      if (cancelled()) throw StateError('Superseded');
      if (!refresh &&
          cached != null &&
          cached.snapshot.isFreshAt(DateTime.now())) {
        return cached.report;
      }
      try {
        final token = await _token();
        if (cancelled()) throw StateError('Superseded');
        return await _service.report(wallets, token, dates.start, dates.end,
            cancelled: cancelled);
      } catch (_) {
        if (!cancelled() && cached != null) return cached.report;
        rethrow;
      }
    }

    final accountIds = selectedWallets?.map((w) => w.account.id).toSet();
    return _openPositionPage((page) => StatefulBuilder(
          builder: (context, update) {
            if (initialReport == null) history ??= load(page, range);
            return FutureBuilder<PortfolioReport>(
              future: history,
              builder: (context, snapshot) {
                final loading = history != null &&
                    snapshot.connectionState != ConnectionState.done;
                final selected = loading
                    ? null
                    : history == null
                        ? initialReport
                        : snapshot.data;
                return _positionDetails(
                  context,
                  entry,
                  selected,
                  accountIds,
                  range,
                  selectedDays,
                  loading: loading,
                  failed: snapshot.hasError,
                  onRetry: () =>
                      update(() => history = load(page, range, refresh: true)),
                  onRangeChanged: (dates, days) => update(() {
                    if (dates != range) {
                      range = dates;
                      visibleOperations = 8;
                      history = load(page, range);
                    }
                    selectedDays = days;
                  }),
                  visibleOperations: visibleOperations,
                  onMoreOperations: () => update(() => visibleOperations += 8),
                );
              },
            );
          },
        ));
  }

  Future<void> _openPositionPage(WidgetBuilder builder) {
    final server = ApiConfig.baseUrl;
    final userId = _auth.user?.id;
    return Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (pageContext) {
        final user = pageContext.watch<AuthProvider>().user;
        if (ApiConfig.baseUrl != server || user?.id != userId) {
          return Scaffold(appBar: AppBar());
        }
        return builder(pageContext);
      },
    ));
  }

  Widget _positionDetails(
    BuildContext detailContext,
    MapEntry<PositionKey, PositionGroup> entry,
    PortfolioReport? report,
    Set<String>? accountIds,
    DateTimeRange range,
    int? selectedDays, {
    required bool loading,
    required bool failed,
    required VoidCallback onRetry,
    required void Function(DateTimeRange, int?) onRangeChanged,
    required int visibleOperations,
    required VoidCallback onMoreOperations,
  }) {
    final g = entry.value, c = g.currency;
    final l = AppLocalizations.of(detailContext),
        hidden = detailContext.watch<PrivacyProvider>().hidden;
    final theme = Theme.of(detailContext).textTheme;
    final q = g.quantity, cost = g.cost, value = g.value;
    final series = accountIds == null
        ? report?.securities[entry.key] ?? []
        : [
            for (final account in accountIds)
              if (report?.positionWallets[(account, entry.key)]
                  case final List<ReturnDay> days)
                days,
          ];
    final ops = (report?.trades[entry.key] ?? [])
        .where(
          (op) =>
              accountIds == null || accountIds.contains(op['account']?['id']),
        )
        .toList()
      ..sort((a, b) => b['date'].compareTo(a['date']) as int);
    String quantity(String raw) {
      final n = double.tryParse(raw);
      return _masked(
        n == null
            ? raw
            : NumberFormat('#,##0.########', l.localeName).format(n),
        hidden,
      );
    }

    final unrealizedVal = cost != null && value != null ? value - cost : null;
    final unitCost = q != null && q > 0 && cost != null ? cost / q : null;
    final symbol = g.lots.first.holding.displayTicker;
    final valuationPrices =
        g.lots.map((lot) => moneyValue(lot.holding.price)).toSet();
    final valuationPrice =
        valuationPrices.length == 1 ? valuationPrices.single : null;
    final valuationPriceText = valuationPrice == null
        ? '—'
        : _masked(displayMoney(detailContext, valuationPrice, c), hidden);
    final totalQtyStr = q == null ? '—' : quantity(q.toString());
    final palette = SureColors.of(detailContext).palette;

    String? marketAccountId(String securityId) {
      HoldingLot? selected;
      var largestValue = -1.0;
      for (final lot in g.lots) {
        if (lot.wallet.account.accountType != 'crypto' ||
            lot.holding.securityId != securityId ||
            lot.holding.currency != c) {
          continue;
        }
        final value =
            moneyValue(lot.holding.amountDecimal ?? lot.holding.amount)?.abs() ??
                0.0;
        if (value > largestValue) {
          selected = lot;
          largestValue = value;
        }
      }
      return selected?.wallet.account.id;
    }

    Widget kpiTile(String label, String val) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: palette.surfaceInset,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: palette.borderSecondary),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.bodySmall?.copyWith(color: palette.textSecondary),
              ),
              const SizedBox(height: 4),
              Text(
                val,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: SureMoney.tabular(theme.titleSmall),
              ),
            ],
          ),
        );

    final result = combineSeriesUnion(series).availableReturn;
    final fullPeriod = result.coversPeriod(range.start, range.end);
    return Scaffold(
      appBar: AppBar(
        title: Text(symbol.isEmpty ? l.accountDetailHoldingFallback : symbol),
        actions: [
          IconButton(
            tooltip: hidden
                ? l.navShowAmounts
                : l.settingsPrivacyHideAmountsLabel,
            icon: Icon(
              hidden
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
            ),
            onPressed: detailContext.read<PrivacyProvider>().toggle,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          key: const ValueKey('position-detail-scroll'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            SureCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(g.name, style: theme.titleLarge),
                  const SizedBox(height: SureSpacing.sm),
                  Text(l.positionValue, style: theme.labelLarge),
                  const SizedBox(height: 10),
                  // Hero value + primary total P&L (PRU) pill
                  Text(
                    _money(value, c, hidden),
                    style: SureMoney.tabular(theme.headlineLarge),
                  ),
                  if (_valuationDates(g.lots.map((lot) =>
                          lot.holding.priceDate ?? lot.holding.date), l)
                      case final String dates)
                    Text(dates, style: theme.bodySmall),
                  const SizedBox(height: 8),
                  if (unrealizedVal != null)
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _unrealizedReturn(
                          unrealizedVal,
                          cost!,
                          c,
                          hidden,
                          style: theme.titleSmall,
                          textAlign: TextAlign.start,
                        ),
                        Text(
                          l.unrealized,
                          style: theme.bodySmall?.copyWith(
                            color: palette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  if (result.hasReturn) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _returnBadge(
                          result,
                          c,
                          hidden,
                          note: fullPeriod
                              ? null
                              : '${l.performancePartialReturn} · ${_returnDates(result)}',
                          style: theme.titleSmall,
                          textAlign: TextAlign.start,
                        ),
                        Text(
                          l.periodGain,
                          style: theme.bodySmall?.copyWith(
                            color: palette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ] else if (loading) ...[
                    const SizedBox(height: 8),
                    const SureSpinner(size: 16),
                  ] else if (failed)
                    TextButton(
                        onPressed: onRetry,
                        child: Text(l.transactionsListRetry))
                  else
                    Text(l.returnUnavailable, style: theme.bodySmall),
                  const SizedBox(height: 16),
                  // 2x2 KPI Grid
                  Row(
                    children: [
                      Expanded(
                        child: kpiTile(
                          l.positionUnits,
                          symbol.isNotEmpty
                              ? '$totalQtyStr $symbol'
                              : totalQtyStr,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                          child: kpiTile(l.positionValuationPrice,
                              valuationPriceText)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: kpiTile(
                          l.positionUnitCost,
                          _money(unitCost, c, hidden),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: kpiTile(
                          l.performanceTotalInvested,
                          _money(cost, c, hidden),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (g.lots
                    .map((lot) => lot.holding.securityId)
                    .whereType<String>()
                    .where((id) => id.isNotEmpty)
                    .firstOrNull
                case final String id) ...[
              const SizedBox(height: SureSpacing.lg),
              PositionMarketPanel(
                securityId: id,
                currency: c,
                service: _service.securityMarket,
                accessToken: _auth.getValidAccessToken,
                hidden: hidden,
                accountId: marketAccountId(id),
                range: range,
                selectedDays: selectedDays,
                onRangeChanged: onRangeChanged,
              ),
            ],
            if (report != null && !loading && !failed) ...[
              const SizedBox(height: SureSpacing.lg),
              SureListGroup(
                header: l.periodTrades,
                children: [
                  if (ops.isEmpty)
                    SureListRow(title: l.cashFlowTransactionsEmpty),
                  for (final op in ops.take(visibleOperations))
                    SureListRow(
                      title: '${op['name']}',
                      subtitle: [
                        if (DateTime.tryParse('${op['date']}')
                            case final DateTime d)
                          _date(d),
                        if (op['account']?['name'] != null)
                          '${op['account']['name']}',
                        _apiPrice(
                          op['amount']?.toString(),
                          op['amount_currency']?.toString() ?? c,
                          hidden,
                        ),
                        if (double.tryParse('${op['fee_decimal']}')
                            case final double fee when fee.isFinite && fee != 0)
                          '${l.positionTradeFee} · ${_apiPrice(op['fee_decimal'].toString(), op['currency']?.toString() ?? c, hidden)}',
                      ].join(' · '),
                    ),
                  if (ops.length > visibleOperations)
                    TextButton(
                      onPressed: onMoreOperations,
                      child: Text(l.budgetCategoryTransactionsLoadMore),
                    ),
                ],
              ),
            ],
            if (g.lots.length > 1) ...[
              const SizedBox(height: SureSpacing.lg),
              SureListGroup(
                header: l.positionWalletBreakdown(g.lots.length),
                children: [
                  for (final p in g.lots)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.wallet.account.name,
                                  style: theme.bodyMedium,
                                ),
                                Text(
                                  '${quantity(p.holding.quantity)}${symbol.isNotEmpty ? " $symbol" : ""}',
                                  style: theme.bodySmall?.copyWith(
                                    color: palette.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            _apiPrice(p.holding.amount, c, hidden),
                            style: SureMoney.tabular(theme.titleSmall),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  double? _walletCash(Account account) => account.cashBalanceAmount;

  List<Widget> _allocation(List<InvestmentAccount> wallets,
      AppLocalizations l, bool hidden, PortfolioReport? report) {
    final types = wallets.map((w) => w.account.accountType).toSet();
    final type = _grouping == _Grouping.type
        ? null
        : (types.contains(_allocationType) ? _allocationType : null);
    final chosen = wallets
        .where((w) => type == null || w.account.accountType == type)
        .toList();
    final all = [for (final w in chosen) ...?w.positions];
    final reporting = all.map((h) => h.reportingCurrency).toSet();
    final converted = reporting.length == 1 &&
        reporting.single != null &&
        all.every(
            (h) => double.tryParse(h.reportingAmount ?? '')?.isFinite == true);
    final rows = <String, List<_AllocationItem>>{};
    final grouped = <(String, String), _AllocationItem>{};
    final invalid = <String>{};
    final cashByCurrency = <String, double>{};
    var cryptoTotalAll = 0.0;
    var investmentsTotalAll = 0.0;
    for (final w in chosen) {
      final cb = _walletCash(w.account);
      if (cb != null && cb > 0) {
        cashByCurrency.update(w.account.currency, (v) => v + cb,
            ifAbsent: () => cb);
      }
    }
    if (chosen.every((w) => w.positions != null)) {
      for (final w in chosen) {
        for (final h in w.positions!) {
          final c = converted ? h.reportingCurrency! : h.currency;
          final n = converted
              ? double.tryParse(h.reportingAmount!)
              : double.tryParse(h.amountDecimal ?? '') ?? moneyValue(h.amount);
          final symbol = h.displayTicker.toUpperCase();
          if (n == null || !n.isFinite || n < 0) {
            invalid.add(c);
            continue;
          }
          if (w.account.accountType == 'crypto') {
            cryptoTotalAll += n;
          } else {
            investmentsTotalAll += n;
          }
          final key = switch (_grouping) {
            _Grouping.security => (c, holdingKey(w.account.id, h)),
            _Grouping.wallet => (c, w.account.id),
            _Grouping.type => (c, w.account.accountType),
          };
          final label = switch (_grouping) {
            _Grouping.security =>
              symbol.isEmpty ? l.accountDetailHoldingFallback : symbol,
            _Grouping.wallet => w.account.name,
            _Grouping.type => _accountTypeLabel(l, w.account.accountType),
          };
          final old = grouped[key];
          final lots = old?.lots ?? <HoldingLot>[];
          lots.add((wallet: w, holding: h));
          grouped[key] = (
            label: label,
            ticker: symbol,
            value: (old?.value ?? 0) + n,
            lots: lots,
          );
        }
      }
      for (final e in grouped.entries) {
        if (!invalid.contains(e.key.$1)) (rows[e.key.$1] ??= []).add(e.value);
      }
    }
    final showsTargets = _grouping == _Grouping.security && type == null;
    final canRebalance = showsTargets &&
        rows.length == 1 &&
        invalid.isEmpty &&
        rows.values.first.every((r) => r.ticker.isNotEmpty) &&
        rows.values.first.map((r) => r.ticker).toSet().length ==
            rows.values.first.length;
    final compare = canRebalance && _targets.isNotEmpty;
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context).textTheme;
    final cashStyle = theme.bodySmall?.copyWith(color: palette.textSecondary);
    String cashNote(String currency) {
      final amount = cashByCurrency[currency];
      return amount == null
          ? l.investmentsWeightBasis
          : l.investmentsCashExcluded(_money(amount, currency, hidden));
    }

    final otherCash = cashByCurrency.keys.where(
      (currency) => !(rows[currency]?.any((item) => item.value > 0) ?? false),
    );
    final compact = MediaQuery.sizeOf(context).width <= 335;
    return [
      Row(
        spacing: SureSpacing.sm,
        children: [
          Expanded(
            child: Row(
              spacing: SureSpacing.sm,
              children: [
                Flexible(flex: 3, child: _groupingFilter(l)),
                if (types.length > 1 && _grouping != _Grouping.type)
                  Flexible(
                    flex: 2,
                    child: _accountTypeFilter(l, types, type, (value) {
                      setState(() => _allocationType = value);
                    }),
                  ),
              ],
            ),
          ),
          if (_targetsKey != null || _preferences != null)
            FilledButton.tonalIcon(
              onPressed: () => _openSmartDcaSheet(
                currency: canRebalance ? rows.keys.first : null,
                items: canRebalance ? rows.values.first : const [],
                securities: {
                  for (final wallet in wallets)
                    for (final holding
                        in wallet.positions ?? const <AccountHolding>[])
                      if (holding.displayTicker.isNotEmpty)
                        holding.displayTicker.toUpperCase():
                            holding.securityName ?? '',
                },
                hidden: hidden,
              ),
              style: FilledButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: SureSpacing.sm),
                minimumSize: const Size(44, 44),
              ),
              icon: compact ? null : const Icon(Icons.balance_outlined, size: 16),
              label: Text(l.rebalanceShort),
            ),
        ],
      ),
      const SizedBox(height: SureSpacing.md),
      if (otherCash.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: SureSpacing.sm),
          child: Text(
            otherCash.map(cashNote).join(' · '),
            textAlign: TextAlign.center,
            style: cashStyle,
          ),
        ),
      if (rows.isEmpty) Text(l.investmentsUnavailable),
      for (final e in rows.entries)
        Builder(builder: (context) {
          final items = e.value..sort((a, b) => b.value.compareTo(a.value));
          final total = items.fold(0.0, (n, r) => n + r.value);
          if (total <= 0) return const SizedBox.shrink();
          const colors = [
            Color(0xff396bd4),
            Color(0xff078b79),
            Color(0xff9958bf),
            Color(0xffbd720c),
            Color(0xffcb5276),
            Color(0xff548631),
            Color(0xff607490)
          ];
          void open(int index) => _openAllocationDetails(items[index], report);

          return Column(children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final size =
                    (constraints.maxWidth * .76).clamp(0, 268).toDouble();
                return Center(
                  child: CashFlowDonutChart(
                    size: size,
                    strokeWidth: size * .085,
                    onSegmentTap: open,
                    hidden: hidden,
                    semanticLabel: '${l.investmentsAllocation} · ${e.key}',
                    segments: [
                      for (var i = 0; i < items.length; i++)
                        DonutSegment(
                          value: items[i].value,
                          color: colors[i % colors.length],
                        ),
                    ],
                    center: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l.positionValue,
                          textAlign: TextAlign.center,
                          style: theme.labelMedium,
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            _money(total, e.key, hidden),
                            style: SureMoney.tabular(theme.headlineSmall),
                          ),
                        ),
                        const SizedBox(height: SureSpacing.xs),
                        Text(
                          cashNote(e.key),
                          textAlign: TextAlign.center,
                          style: cashStyle,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: SureSpacing.lg),
            SureListGroup(children: [
              for (var i = 0; i < items.length; i++)
                SureListRow(
                    onTap: () => open(i),
                    leading: Icon(Icons.circle,
                        color: colors[i % colors.length], size: 10),
                    title: items[i].label,
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(_money(items[i].value, e.key, hidden),
                              style: SureMoney.tabular(theme.titleSmall)),
                          Text(_ratio(items[i].value / total, hidden),
                              style: theme.bodySmall
                                  ?.copyWith(color: palette.textSecondary)),
                        ],
                      ),
                      const SizedBox(width: SureSpacing.sm),
                      SureIcon(SureIcons.chevronRight,
                          size: 16, color: palette.textSubdued),
                    ]),
                    subtitle: compare
                        ? _targetText(
                            l, items[i].ticker, items[i].value / total, hidden)
                        : null),
              if (compare)
                for (final t in _targets.keys
                    .where((s) => !items.any((i) => i.ticker == s)))
                  SureListRow(
                      title: t,
                      subtitle: _targetText(l, t, 0, hidden),
                      trailing: Text(_ratio(0, hidden))),
            ]),
            if (_grouping == _Grouping.security && items.length > 1) ...[
              const SizedBox(height: SureSpacing.lg),
              _buildConcentrationCard(
                l: l,
                hidden: hidden,
                summary: RebalancingEngine.analyzeConcentration(
                  holdings: [
                    for (final item in items)
                      (label: item.label, value: item.value),
                  ],
                  cryptoValue: cryptoTotalAll,
                  investmentsValue: investmentsTotalAll,
                ),
              ),
            ],
          ]);
        }),
    ];
  }

  Widget _buildConcentrationCard({
    required AppLocalizations l,
    required bool hidden,
    required ConcentrationSummary summary,
  }) {
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context).textTheme;
    final hasAlert =
        summary.highSingleConcentration || summary.highTop3Concentration;
    return SureCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(l.concentrationTitle, style: theme.titleSmall),
              ),
              if (hasAlert)
                Icon(Icons.warning_amber_rounded,
                    size: 18, color: palette.warning),
            ],
          ),
          const SizedBox(height: SureSpacing.sm),
          Wrap(
            spacing: SureSpacing.lg,
            runSpacing: SureSpacing.xs,
            children: [
              if (summary.highSingleConcentration)
                Text(
                  l.concentrationSingleAlert(
                    summary.top1Label ?? '',
                    _ratio(summary.top1Weight, hidden),
                  ),
                  style: theme.bodySmall?.copyWith(color: palette.warning),
                )
              else if (summary.top1Label != null)
                Text(
                  'Top 1 (${summary.top1Label}): ${_ratio(summary.top1Weight, hidden)}',
                  style: theme.bodySmall?.copyWith(color: palette.textSecondary),
                ),
              if (!summary.highSingleConcentration &&
                  summary.highTop3Concentration)
                Text(
                  l.concentrationTop3Alert(
                    _ratio(summary.top3Weight, hidden),
                  ),
                  style: theme.bodySmall?.copyWith(color: palette.warning),
                )
              else if (summary.holdingCount >= 3)
                Text(
                  'Top 3: ${_ratio(summary.top3Weight, hidden)}',
                  style: theme.bodySmall?.copyWith(color: palette.textSecondary),
                ),
              if (summary.cryptoWeight > 0 && summary.investmentsWeight > 0)
                Text(
                  '${l.investmentType} ${_ratio(summary.investmentsWeight, hidden)} · ${l.cryptoAccountType} ${_ratio(summary.cryptoWeight, hidden)}',
                  style: theme.bodySmall?.copyWith(color: palette.textSecondary),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _openSmartDcaSheet({
    required String? currency,
    required List<_AllocationItem> items,
    required Map<String, String> securities,
    required bool hidden,
  }) async {
    final values = <String, double>{
      for (final item in items) item.ticker: item.value,
    };
    Future<bool> editTargets() => _editTargets(
          securities: securities,
          currentValues: currency == null ? null : values,
        );
    if (_targets.isEmpty && !await editTargets()) return;
    if (!mounted) return;
    double? contribution;
    var buyOnly = true;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            final l = AppLocalizations.of(sheetContext);
            final palette = SureColors.of(sheetContext).palette;
            final theme = Theme.of(sheetContext).textTheme;
            final entered = contribution;
            final plan = currency == null || entered == null || _targets.isEmpty
                ? null
                : RebalancingEngine.compute(
                    currentValues: values,
                    targetsPercent: _targets,
                    contribution: entered,
                    buyOnly: buyOnly,
                    minorUnitScale: minorScale(currency),
                  );
            return Padding(
              padding: EdgeInsets.fromLTRB(
                SureSpacing.xl,
                0,
                SureSpacing.xl,
                SureSpacing.xl + MediaQuery.viewInsetsOf(sheetContext).bottom,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(l.rebalanceTitle, style: theme.titleLarge),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        onPressed: () async {
                          final saved = await editTargets();
                          if (saved && sheetContext.mounted) {
                            setSheetState(() {});
                          }
                        },
                        icon: const Icon(Icons.tune, size: 18),
                        label: Text(l.investmentsTargets),
                      ),
                    ),
                    if (currency == null) Text(l.investmentsTargetsUnavailable),
                    if (currency != null && _targets.isNotEmpty) ...[
                      TextFormField(
                        initialValue: entered?.toString(),
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: InputDecoration(
                          labelText: l.rebalanceContributionLabel,
                          suffixText: currency,
                        ),
                        onChanged: (raw) {
                          final parsed =
                              double.tryParse(raw.trim().replaceAll(',', '.'));
                          setSheetState(() => contribution =
                              parsed != null && parsed.isFinite && parsed >= 0
                                  ? parsed
                                  : null);
                        },
                      ),
                      const SizedBox(height: SureSpacing.md),
                      SureSegmentedControl<bool>(
                        selected: buyOnly,
                        onChanged: (v) => setSheetState(() => buyOnly = v),
                        segments: [
                          SureSegment(value: true, label: l.rebalanceBuyOnly),
                          SureSegment(value: false, label: l.rebalanceFull),
                        ],
                      ),
                    ],
                    if (plan != null && currency != null) ...[
                      const SizedBox(height: SureSpacing.lg),
                      SureListGroup(
                        children: [
                          for (final item in plan.items)
                            SureListRow(
                              title: item.ticker,
                              subtitle:
                                  '${_ratio(item.currentWeight, hidden)} → ${_ratio(item.postWeight, hidden)} (${l.rebalanceTargetShort(_ratio(item.targetPercent / 100, hidden))})',
                              trailing: Text(
                                item.tradeAmount.abs() <
                                        .5 / minorScale(currency)
                                    ? '—'
                                    : '${item.tradeAmount > 0 ? '+' : ''}${_money(item.tradeAmount, currency, hidden)}',
                                style: SureMoney.tabular(
                                  theme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: item.tradeAmount > 0
                                        ? palette.success
                                        : item.tradeAmount < 0
                                            ? palette.destructive
                                            : palette.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openAllocationDetails(
      _AllocationItem item, PortfolioReport? report) {
    final positions = groupHoldingLots(item.lots);
    final wallet =
        _grouping == _Grouping.wallet ? item.lots.first.wallet : null;
    final historyWallets = {
      for (final lot in item.lots) lot.wallet.account.id: lot.wallet,
    }.values.toList();

    PeriodReturn performance(MapEntry<PositionKey, PositionGroup> position) =>
        combineSeriesUnion([
          for (final account in position.value.lots
              .map((lot) => lot.wallet.account.id)
              .toSet())
            if (report?.positionWallets[(account, position.key)]
                case final List<ReturnDay> days)
              days,
        ]);

    if (wallet == null && positions.length == 1) {
      final position = positions.entries.single;
      return _openPositionDetails(position, report, null,
          historyWallets: historyWallets);
    }

    return _openPositionPage((detailContext) {
      final l = AppLocalizations.of(detailContext);
      final hidden = detailContext.watch<PrivacyProvider>().hidden;
      return Scaffold(
          appBar: AppBar(title: Text(item.label)),
          body: SafeArea(
              top: false,
              child: ListView(
                  padding: const EdgeInsets.all(SureSpacing.xl),
                  children: [
                    for (final position in positions.entries)
                      _positionTile(position, l, hidden, report,
                          wallet: wallet,
                          performance: performance(position),
                          historyWallets: historyWallets),
                  ])));
    });
  }

  String _targetText(
      AppLocalizations l, String ticker, double weight, bool hidden) {
    final target = _targets[ticker] ?? 0;
    final gap =
        NumberFormat.decimalPatternDigits(locale: _locale, decimalDigits: 1)
            .format(weight * 100 - target);
    return l.investmentsTargetComparison(
        _ratio(target / 100, hidden), _masked('$gap pp', hidden));
  }

  ChartHeadline? _currentPortfolioValue(
      String currency,
      List<InvestmentAccount> wallets,
      Iterable<PositionGroup> groups,
      DateTime today,
      AppLocalizations l) {
    final value = _positionsValue(wallets, groups);
    if (value == null) return null;
    final cashAccounts = wallets
        .where((w) => w.account.currency == currency)
        .map((w) => w.account);
    final holdingDates = [
      for (final group in groups)
        for (final lot in group.lots)
          dayOf(lot.holding.priceDate ?? lot.holding.date),
    ];
    if (holdingDates.any((date) => date.isAfter(today))) return null;
    var total = value;
    var partialCash = false;
    var hasCash = false;
    if (_includeCash) {
      for (final account in cashAccounts) {
        final amount = _walletCash(account);
        final balanceDate = account.balanceDate;
        if (amount != null &&
            (amount == 0 ||
                (balanceDate != null && !dayOf(balanceDate).isAfter(today)))) {
          total += amount;
          hasCash = true;
          if (amount != 0 && balanceDate != null) {
            holdingDates.add(dayOf(balanceDate));
          }
        } else {
          partialCash = true;
        }
      }
    }
    if (groups.isEmpty && partialCash && !hasCash) return null;

    return (
      value: total,
      caption: ' ',
    );
  }

  String _positionDates(PositionGroup group, AppLocalizations l) {
    final dated = group.lots.every((lot) => lot.holding.priceDate != null);
    final dates = group.lots
        .map((lot) => dayOf(lot.holding.priceDate ?? lot.holding.date))
        .toList()
      ..sort();
    final range = _shortRange(dates.first, dates.last);
    if (!dated) return '${l.positionValue} · $range';
    if (dates.first == dates.last) return l.positionQuoteAsOf(range);
    return l.portfolioMixedDates(_date(dates.first), _date(dates.last));
  }

  String? _valuationDates(Iterable<DateTime> values, AppLocalizations l) {
    final dates = values.map(dayOf).toSet().toList()..sort();
    if (dates.isEmpty) return null;
    if (dates.length == 1) return l.valuationAsOf(_date(dates.single));
    return l.portfolioMixedDates(_date(dates.first), _date(dates.last));
  }

  List<Widget> _performanceView(List<InvestmentAccount> wallets,
      AppLocalizations l, bool hidden, PortfolioReport? report,
      {Widget? status}) {
    final types = wallets.map((w) => w.account.accountType).toSet();
    final type = types.contains(_performanceType) ? _performanceType : null;
    final visible = wallets
        .where((w) => type == null || w.account.accountType == type)
        .toList();
    final scope =
        visible.where((w) => w.account.id == _performanceWallet).firstOrNull;
    final investedOnly = !_includeCash;
    List<ReturnDay> walletSeries(WalletKey key) {
      if (report == null) return [];
      if (investedOnly) {
        final invested = report.cryptoInvested[key];
        return invested ?? <ReturnDay>[];
      }
      return report.wallets[key] ?? <ReturnDay>[];
    }

    final range = _range();
    final showCurrent = !_rateCurve && range.$2 == dayOf(DateTime.now());
    final selectedWallets = scope == null ? visible : [scope];
    final currentGroups = showCurrent
        ? groupPositions(selectedWallets)
        : <PositionKey, PositionGroup>{};
    final currencies = {
      for (final w in selectedWallets) w.account.currency,
      for (final key in currentGroups.keys) key.currency,
    };
    final valueLabel = investedOnly ? l.positionValue : l.portfolioTotalValue;
    final palette = SureColors.of(context).palette;
    return [
      Row(
        spacing: SureSpacing.sm,
        children: [
          Expanded(
            child: Row(spacing: SureSpacing.sm, children: [
              Flexible(
                flex: scope == null && type != null ? 4 : 5,
                child: SureFilter<String>.menu(
                  title: l.filterPortfolio,
                  icon: Icons.account_balance_wallet_outlined,
                  label: scope == null ? l.chartWalletsAll : null,
                  value: scope?.account.id ?? '',
                  options: {
                    '': l.performanceScope,
                    for (final wallet in visible)
                      wallet.account.id: wallet.account.name,
                  },
                  onChanged: (id) => setState(() {
                    _performanceWallet = id.isEmpty ? null : id;
                  }),
                ),
              ),
              Flexible(
                flex: 5,
                child: _accountTypeFilter(l, types, type, (value) {
                  if (value == type) return;
                  setState(() {
                    _performanceType = value;
                    _performanceWallet = null;
                  });
                }, allLabel: l.transactionFormTypeLabel),
              ),
            ]),
          ),
          _performanceCashToggle(l,
              iconOnly: MediaQuery.sizeOf(context).width < 360 &&
                  (scope != null || type != null)),
        ],
      ),
      if (_overlappingReports.contains(range))
        Text(l.performanceCachedData,
            style: Theme.of(context)
                .textTheme
                .labelSmall
                ?.copyWith(color: palette.textSecondary)),
      for (final c in currencies)
        Builder(builder: (context) {
          final firstCurrency = c == currencies.first;
          final accounts =
              selectedWallets.where((w) => w.account.currency == c).toList();
          final groups = currentGroups.entries
              .where((entry) => entry.key.currency == c)
              .map((entry) => entry.value);
          final current = showCurrent &&
                  (groups.isNotEmpty || !investedOnly || currentGroups.isEmpty)
              ? _currentPortfolioValue(c, selectedWallets, groups, range.$2, l)
              : null;
          final series = [
            for (final w in accounts)
              walletSeries((account: w.account.id, currency: c)),
          ];
          final missingHistory = series.any((days) => days.isEmpty);
          final window = portfolioReturnWindow(series, range.$1, range.$2,
              investedOnly: investedOnly);
          final r = window.full;
          if (r.days.isEmpty) {
            if (current != null) {
              final theme = Theme.of(context).textTheme;
              return SureCard(
                margin: const EdgeInsets.only(top: SureSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (firstCurrency) _performanceMetric(l),
                    Text(valueLabel, style: theme.labelLarge),
                    Text(_money(current.value, c, hidden),
                        style: SureMoney.tabular(theme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w600))),
                    Row(
                      spacing: SureSpacing.sm,
                      children: [
                        Expanded(
                          child: Text(
                            current.caption,
                            style: theme.bodySmall
                                ?.copyWith(color: palette.textSecondary),
                          ),
                        ),
                      ],
                    ),
                    if (report != null && accounts.isNotEmpty) ...[
                      const SizedBox(height: SureSpacing.sm),
                      Text(
                          investedOnly
                              ? l.performanceMissingHoldingsHistory
                              : l.performanceMissingPortfolioHistory,
                          style: theme.bodySmall),
                    ],
                  ],
                ),
              );
            }
            return Column(children: [
              if (firstCurrency) _performanceMetric(l),
              if (report != null)
                ListTile(
                  title: Text(c),
                  subtitle: Text(investedOnly
                      ? l.performanceMissingHoldingsHistory
                      : l.coverageIncomplete),
                ),
            ]);
          }
          String cash(int? n) =>
              _money(n == null ? null : n / minorScale(c), c, hidden);
          final years = r.days.map((d) => d.date.year).toSet();
          final first = r.days.first.date, last = r.days.last.date;
          final valueCoverage =
              partialPortfolioValueDates(r.days.map((d) => d.date), series);
          final partialDateLabels = valueCoverage.map((date, coverage) {
            final oldest = coverage.oldestCarriedClose;
            if (oldest == null) {
              return MapEntry(
                  date, '${_date(date)} · ${l.portfolioPartialValue}');
            }
            final format = oldest.year == date.year
                ? DateFormat.MMMd(_locale)
                : DateFormat.yMMMd(_locale);
            final dates = l.portfolioMixedDates(
                format.format(oldest), format.format(date));
            return MapEntry(
                date,
                coverage.missingAccount
                    ? '$dates · ${l.portfolioPartialValue}'
                    : dates);
          });
          int? cashAtClose;
          if (_includeCash &&
              !_rateCurve &&
              current == null &&
              report != null) {
            final investedCloses = accounts
                .where((w) => w.account.currency == c)
                .map((w) => report
                    .cryptoInvested[(account: w.account.id, currency: c)]
                    ?.where((day) => day.date == last)
                    .firstOrNull
                    ?.close)
                .toList();
            if (investedCloses.isNotEmpty && !investedCloses.contains(null)) {
              final diff = r.days.last.close -
                  investedCloses.cast<int>().reduce((a, b) => a + b);
              if (diff != 0) cashAtClose = diff;
            }
          }
          final coversPeriod = r.coversPeriod(range.$1, range.$2);
          final partial = r.gain == null || r.twr == null;
          final estimate = window.estimate;
          final useEstimatedCurve = _rateCurve && window.useEstimate;
          final chartPoints = useEstimatedCurve
              ? estimate
              : _rateCurve && partial && r.partialReturn.days.isNotEmpty
                  ? r.partialReturn.points
                  : r.points;
          final verified = chartPoints.where((p) => p.rate != null).lastOrNull;
          // A mixed valuation can outlast the return series. Only extend a
          // visual guide across consecutive dates with a known older close.
          final lastRate = verified?.day.date;
          DateTime? guideEnd;
          if (_rateCurve && lastRate != null) {
            for (var date = lastRate.add(const Duration(days: 1));
                !date.isAfter(last);
                date = date.add(const Duration(days: 1))) {
              final coverage = valueCoverage[date];
              if (coverage == null ||
                  coverage.missingAccount ||
                  coverage.oldestCarriedClose == null) break;
              guideEnd = date;
            }
          }
          final guide = guideEnd != null && lastRate != null
              ? (through: guideEnd, label: l.chartReturnGuide(_date(lastRate)))
              : null;
          // A cumulative estimate can omit a daily factor even if the following
          // day has all of its own quotes. Never bridge the missing interval.
          if (useEstimatedCurve) {
            ReturnDay? previous;
            var omittedFactor = false;
            for (final point in chartPoints) {
              final day = point.day;
              if (previous != null &&
                  (day.date.difference(previous.date).inDays != 1 ||
                      day.open != previous.close)) {
                omittedFactor = true;
              }
              if (omittedFactor) {
                partialDateLabels.putIfAbsent(
                    day.date, () => '${_date(day.date)} · ${l.chartEstimate}');
              }
              previous = day;
            }
          }
          final affected = <(String, DateTime)>[];
          for (var index = 0; index < accounts.length; index++) {
            final unchecked =
                series[index].where((day) => !day.verified).firstOrNull;
            if (unchecked != null) {
              affected.add((accounts[index].account.name, unchecked.date));
            }
          }
          final theme = Theme.of(context).textTheme;
          final coveredFrom =
              useEstimatedCurve ? estimate.first.day.date : first;
          final coveredThrough =
              useEstimatedCurve ? estimate.last.day.date : last;
          final result = r.availableReturn;
          final hasFullResult = coversPeriod && r.hasReturn;
          final hasPartialResult = !hasFullResult && result.hasReturn;
          Iterable<Widget> missingRecords() sync* {
            if (valueCoverage.isEmpty) return;
            for (var i = 0; i < accounts.length; i++) {
              final days = series[i];
              final present = days.map((d) => d.date).toSet();
              final missing = valueCoverage.keys
                  .where((date) => !present.contains(date))
                  .toList();
              if (missing.isEmpty) continue;
              final spans = <String>[];
              var from = missing.first;
              for (var j = 0; j < missing.length; j++) {
                final to = missing[j];
                if (j + 1 < missing.length &&
                    missing[j + 1].difference(to).inDays == 1) continue;
                spans.add(
                    from == to ? _date(to) : '${_date(from)} – ${_date(to)}');
                if (j + 1 < missing.length) from = missing[j + 1];
              }
              yield Padding(
                padding: const EdgeInsets.only(top: SureSpacing.sm),
                child: Text(
                    l.chartMissingRecords(
                        accounts[i].account.name, spans.join(', ')),
                    style: theme.bodySmall),
              );
              if (days.isNotEmpty && days.last.date.isBefore(last)) {
                yield Text(l.chartLastRecord(_date(days.last.date)),
                    style: theme.bodySmall);
              }
            }
          }

          final historyDetails = IconButton(
            key: const ValueKey('portfolio-history-details'),
            icon: Icon(Icons.info_outline, color: palette.textSecondary),
            tooltip: l.performanceHistoryDetails,
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              showDragHandle: true,
              builder: (context) => ConstrainedBox(
                constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * .8),
                child: PortfolioHistorySheet(
                  start: range.$1 ?? first,
                  end: range.$2,
                  currency: c,
                  metric: _rateCurve ? l.chartReturn : valueLabel,
                  includeCash: _includeCash,
                  wallets: [
                    for (var i = 0; i < accounts.length; i++)
                      (name: accounts[i].account.name, days: series[i]),
                  ],
                  plotted: {
                    for (final p in chartPoints)
                      if (!_rateCurve || p.rate != null) p.day.date,
                  },
                  partial: partialDateLabels.keys.toSet(),
                  details: [
                    if (guide != null)
                      Text(guide.label, style: theme.bodySmall),
                    if (useEstimatedCurve)
                      Text('${l.chartReturn} · ${l.chartEstimate}',
                          style: theme.bodySmall),
                    if (missingHistory)
                      Text(
                        investedOnly
                            ? l.performanceMissingHoldingsHistory
                            : l.performanceMissingPortfolioHistory,
                      ),
                    if (coveredFrom != (range.$1 ?? first) ||
                        coveredThrough != range.$2)
                      Text('${_date(coveredFrom)} – ${_date(coveredThrough)}',
                          style: theme.bodySmall),
                    if (useEstimatedCurve && window.changingScope)
                      Text(l.performanceObservedAccounts,
                          style: theme.bodySmall)
                    else if (useEstimatedCurve)
                      Text(l.performancePartialReturn, style: theme.bodySmall)
                    else if (hasPartialResult)
                      Text(
                        '${l.performancePartialReturn} · ${_returnDates(result)}',
                        style: theme.bodySmall,
                      ),
                    if (guide == null &&
                        !useEstimatedCurve &&
                        verified != null &&
                        verified.day.date != last)
                      Text(
                        l.performanceLastVerified(_date(verified.day.date)),
                        style: theme.bodySmall,
                      ),
                    ...missingRecords(),
                    for (final (name, day) in affected)
                      Text(
                        l.performanceCheckAccount(name, _date(day)),
                        style: theme.bodySmall,
                      ),
                  ],
                ),
              ),
            ),
          );
          final change = hasFullResult
              ? r
              : hasPartialResult
                  ? result
                  : null;
          final gain = change?.gain;
          final note = hasPartialResult
              ? '${l.performancePartialReturn} · ${_returnDates(result)}'
              : null;
          return SureCard(
              margin: const EdgeInsets.only(top: SureSpacing.md),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (firstCurrency) _performanceMetric(l),
                    if (!hidden)
                      PortfolioCurve(
                          key: ValueKey((
                            scope?.account.id,
                            type,
                            c,
                            _period,
                            _custom,
                            investedOnly,
                            _rateCurve
                          )),
                          points: chartPoints,
                          estimatedRange: useEstimatedCurve || guide != null
                              ? range
                              : null,
                          lastValueGuide: guide,
                          headerAction: historyDetails,
                          valueLabel: valueLabel,
                          change: _rateCurve
                              ? useEstimatedCurve || gain == null
                                  ? null
                                  : SureGainBadge(
                                      amount: gain / minorScale(c),
                                      currency: c,
                                      note: note,
                                      style: theme.titleSmall)
                              : _returnBadge(change, c, hidden,
                                  note: note,
                                  style: theme.titleSmall,
                                  textAlign: TextAlign.start,
                                  emptyText: l.returnUnavailable),
                          headline: current,
                          hideDefaultDate: useEstimatedCurve,
                          partialDateLabels: partialDateLabels,
                          rate: _rateCurve,
                          currency: c,
                          scale: minorScale(c),
                          locale: _locale)
                    else
                      const Text('••••'),
                    const SizedBox(height: 10),
                    if (cashAtClose != null) ...[
                      const SizedBox(height: 8),
                      Text(l.cashAtClose(_date(last), cash(cashAtClose)),
                          style: theme.bodySmall
                              ?.copyWith(color: palette.textSecondary)),
                    ],
                    if (r.gain != null && r.deposits != null) ...[
                      const SizedBox(height: 6),
                      Text('${l.netContributions} · ${cash(r.deposits)}',
                          style: theme.bodySmall
                              ?.copyWith(color: palette.textSecondary)),
                    ],
                    if (r.annualizedPersonalReturn != null)
                      ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(l.personalReturn),
                          trailing: SureGainBadge(
                            percent: r.annualizedPersonalReturn,
                            hidden: hidden,
                            style: theme.titleSmall,
                          )),
                    if ((_period == 4 || _period >= 1900 || _period == 2) &&
                        years.length > 1) ...[
                      const SizedBox(height: 8),
                      Text(l.annualReturns, style: theme.titleMedium),
                      for (final year in years.toList().reversed)
                        Builder(builder: (context) {
                          final y = PeriodReturn(r.days
                              .where((d) => d.date.year == year)
                              .toList());
                          return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                  '${_date(y.days.first.date)} – ${_date(y.days.last.date)}'),
                              subtitle: Text(y.gain == null &&
                                      y.hasEstimatedReturn
                                  ? _shortRange(y.partialReturn.days.first.date,
                                      y.partialReturn.days.last.date)
                                  : '${l.netContributions}: ${cash(y.deposits)}'),
                              trailing: _returnBadge(
                                  y.availableReturn, c, hidden,
                                  style: theme.titleSmall));
                        }),
                    ],
                  ]));
        }),
      if (status != null) status,
      _periodShortcuts(l),
    ];
  }

  Widget _performanceMetric(AppLocalizations l) => Padding(
        padding: const EdgeInsets.only(bottom: SureSpacing.md),
        child: SureSegmentedControl<bool>(
          selected: _rateCurve,
          segments: [
            SureSegment(value: false, label: l.performanceValue),
            SureSegment(value: true, label: l.chartReturn),
          ],
          onChanged: (rate) => setState(() => _rateCurve = rate),
        ),
      );

  Widget _performanceCashToggle(AppLocalizations l, {required bool iconOnly}) =>
      Semantics(
        label: l.includeCash,
        toggled: _includeCash,
        onTap: () => _setIncludeCash(!_includeCash),
        excludeSemantics: true,
        child: InkWell(
          onTap: () => _setIncludeCash(!_includeCash),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: 44,
              maxWidth: MediaQuery.sizeOf(context).width * .30,
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (iconOnly)
                Tooltip(
                  message: l.liquidAccounts,
                  child: const Icon(Icons.payments_outlined, size: 18),
                )
              else
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(l.liquidAccounts,
                        maxLines: 1,
                        style: Theme.of(context).textTheme.labelMedium),
                  ),
                ),
              SizedBox(
                  width: 44,
                  height: 44,
                  child: FittedBox(
                    child: Switch.adaptive(
                      value: _includeCash,
                      onChanged: _setIncludeCash,
                    ),
                  )),
            ]),
          ),
        ),
      );

  Widget _periodShortcuts(AppLocalizations l) {
    final year = DateTime.now().year;
    final palette = SureColors.of(context).palette;
    final extraPeriods = {
      4: l.allTime,
      5: l.customDates,
      for (var y = year - 1; y >= year - 5; y--) y: '$y',
    };
    return SureChartPeriods<int>(
      periods: {
        6: l.performanceTodayShort,
        7: l.performanceWeekShort,
        0: l.positionPriceMonthShort,
        1: l.positionPriceQuarterShort,
        2: l.performanceYtdShort,
        3: l.performanceYearShort,
      },
      fullLabels: {6: l.performanceRangeToday, 2: l.performanceRangeYtd},
      selected: _period,
      onChanged: _selectPeriod,
      calendar: Semantics(
        selected: extraPeriods.containsKey(_period),
        child: PopupMenuButton<int>(
          tooltip: l.filterOtherPeriods,
          initialValue: _period,
          onSelected: _selectPeriod,
          icon: Icon(Icons.date_range_outlined,
              size: 18,
              color: extraPeriods.containsKey(_period)
                  ? palette.info
                  : palette.textSecondary),
          itemBuilder: (_) => [
            for (final entry in extraPeriods.entries)
              CheckedPopupMenuItem(
                value: entry.key,
                checked: _period == entry.key,
                child: Text(entry.value),
              ),
          ],
        ),
      ),
    );
  }

  Widget _error(AppLocalizations l, Object? error, VoidCallback retry) {
    final unauthorized = error is InvestmentLoadException && error.unauthorized;
    return unauthorized
        ? SureStatus(
            title: l.investmentsSignIn,
            icon: Icons.lock_outline,
            onRetry: retry)
        : SureStatus.loadError(onRetry: retry);
  }

  String _masked(String value, bool hidden) =>
      hidden ? MoneyMasker.mask(value) : value;
}
