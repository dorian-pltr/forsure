import '../widgets/sure_refresh_scroll_view.dart';
import '../widgets/sure_status.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import '../models/portfolio_history.dart';
import '../services/portfolio_report.dart';
import '../widgets/cash_flow_donut_chart.dart';
import '../widgets/portfolio_curve.dart';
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
import '../widgets/sure_chip.dart';
import '../theme/sure_colors.dart';
import '../widgets/money_text.dart';
import '../widgets/sure_segmented_control.dart';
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
    _loadTargets();
    _cache.addInvalidationListener(_onCacheInvalidated);
  }

  @override
  void dispose() {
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
      final text = preferences.getString(key);
      if (text != null && mounted) {
        final targets = _parseTargets(text);
        if (targets != null) setState(() => _targets.addAll(targets));
      }
    } catch (_) {
      // The positions are independent of this optional personal preference.
    }
    if (widget.service == null && mounted) {
      unawaited(_syncTargetsWithRemote(key));
    }
  }

  Future<void> _syncTargetsWithRemote(String key) async {
    try {
      final token = await _auth.getValidAccessToken();
      if (token == null || !mounted) return;
      final remote = await ForSureStateSync.instance
          .fetchState(accessToken: token);
      if (remote == null || !mounted) return;
      if (_targets.isEmpty && remote.targets.isNotEmpty) {
        final serialized = remote.targets.entries
            .map((e) => '${e.key}=${e.value}')
            .join('\n');
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(key, serialized);
        if (!mounted) return;
        setState(() {
          _targets
            ..clear()
            ..addAll(remote.targets);
        });
      } else if (_targets.isNotEmpty && remote.targets.isEmpty) {
        await ForSureStateSync.instance.pushPatch(
          accessToken: token,
          targets: Map<String, double>.from(_targets),
        );
      }
    } catch (_) {
      // Optional server sync never blocks local preferences.
    }
  }

  Future<void> _pushTargetsToRemote(Map<String, double> targets) async {
    if (widget.service != null) return;
    try {
      final token = await _auth.getValidAccessToken();
      if (token == null) return;
      await ForSureStateSync.instance.pushPatch(
        accessToken: token,
        targets: targets,
      );
    } catch (_) {
      // Optional server sync never blocks local saves.
    }
  }

  static Map<String, double>? _parseTargets(String text) {
    final targets = <String, double>{};
    for (final line in text.split('\n').map((line) => line.trim())) {
      if (line.isEmpty) continue;
      final match =
          RegExp(r'^([A-Za-z0-9._-]+)\s*=\s*(\d+(?:[.,]\d{1,2})?)\s*%?$')
              .firstMatch(line);
      if (match == null) return null;
      final ticker = match[1]!.toUpperCase();
      if (targets.containsKey(ticker)) return null;
      final percent = double.parse(match[2]!.replaceAll(',', '.'));
      if (percent > 100) return null;
      targets[ticker] = percent;
    }
    final total = targets.values.fold<double>(0, (sum, value) => sum + value);
    return targets.isEmpty || (total - 100).abs() < 0.0001 ? targets : null;
  }

  Future<void> _editTargets(Iterable<String> heldTickers) async {
    final key = _targetsKey;
    if (key == null) return;
    final l = AppLocalizations.of(context);
    final tickers = {
      ...heldTickers.where((ticker) => ticker.isNotEmpty),
      ..._targets.keys
    }.toList()
      ..sort();
    final weights = {
      for (final ticker in tickers) ticker: _targets[ticker]?.toString() ?? ''
    };
    var pendingTicker = '';
    var tickerFieldRevision = 0;
    final validTicker = RegExp(r'^[A-Z0-9._-]{1,32}$');
    final targets = await showDialog<Map<String, double>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) {
          final parsed = _parseTargets(weights.entries
              .where((entry) => entry.value.trim().isNotEmpty)
              .map((entry) => '${entry.key}=${entry.value.trim()}')
              .join('\n'));
          final canSave = parsed != null && parsed.length <= 100;
          final total = weights.values.fold(0.0, (sum, value) {
            final percent = double.tryParse(value.replaceAll(',', '.'));
            return sum + (percent != null && percent.isFinite ? percent : 0);
          });
          final canAdd = validTicker.hasMatch(pendingTicker) &&
              !weights.containsKey(pendingTicker);
          void addTicker() {
            if (!canAdd) return;
            update(() {
              weights[pendingTicker] = '';
              pendingTicker = '';
              tickerFieldRevision++;
            });
          }

          return AlertDialog(
            title: Text(l.investmentsTargets),
            content: SizedBox(
              width: 360,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(l.investmentsTargetsTotal(_ratio(total / 100, false))),
                    if (!canSave) Text(l.investmentsInvalidTargets),
                    for (final entry in weights.entries)
                      Padding(
                        padding: const EdgeInsets.only(top: SureSpacing.sm),
                        child: TextFormField(
                          key: ValueKey(entry.key),
                          initialValue: entry.value,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: InputDecoration(
                              labelText: entry.key, suffixText: '%'),
                          onChanged: (value) =>
                              update(() => weights[entry.key] = value),
                        ),
                      ),
                    const SizedBox(height: SureSpacing.sm),
                    TextFormField(
                      key: ValueKey(tickerFieldRevision),
                      textCapitalization: TextCapitalization.characters,
                      onChanged: (value) => update(
                          () => pendingTicker = value.trim().toUpperCase()),
                      onFieldSubmitted: (_) => addTicker(),
                      decoration: InputDecoration(
                        labelText: l.investmentsAddTicker,
                        suffixIcon: IconButton(
                          tooltip: l.investmentsAddTicker,
                          onPressed: canAdd ? addTicker : null,
                          icon: const Icon(Icons.add),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child:
                    Text(MaterialLocalizations.of(context).cancelButtonLabel),
              ),
              FilledButton(
                onPressed:
                    canSave ? () => Navigator.pop(context, parsed) : null,
                child: Text(l.commonSave),
              ),
            ],
          );
        },
      ),
    );
    if (targets == null || !mounted) return;
    try {
      final text = targets.entries
          .map((entry) => '${entry.key}=${entry.value}')
          .join('\n');
      final preferences = await SharedPreferences.getInstance();
      if (!await preferences.setString(key, text)) {
        throw const InvestmentLoadException();
      }
      if (!mounted) return;
      setState(() {
        _targets
          ..clear()
          ..addAll(targets);
      });
      unawaited(_pushTargetsToRemote(targets));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.investmentsTargetSaveError)),
        );
      }
    }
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
                            SureSpacing.xs, SureSpacing.xl, SureSpacing.lg),
                        child: _viewSelector(l),
                      ),
                    ),
                    SliverToBoxAdapter(child: _controls(l)),
                    SliverPadding(
                      padding: _scrollPadding(SureSpacing.xl),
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

  EdgeInsets _scrollPadding(double inset) => EdgeInsets.fromLTRB(
      inset, inset, inset, inset + MediaQuery.paddingOf(context).bottom);

  Widget _viewSelector(AppLocalizations l) {
    final tabs = [
      SureSegment(value: _View.positions, label: l.investmentsPositions),
      SureSegment(value: _View.allocation, label: l.investmentsAllocation),
      SureSegment(value: _View.performance, label: l.investmentsPerformance)
    ];
    void choose(_View view) => setState(() => _view = view);
    return LayoutBuilder(builder: (context, box) {
      final style = Theme.of(context).textTheme.labelLarge!;
      final scaler = MediaQuery.textScalerOf(context);
      final fits = tabs.every((tab) {
        final painter = TextPainter(
            text: TextSpan(
                text: tab.label,
                style: style.copyWith(fontWeight: FontWeight.w600)),
            textScaler: scaler,
            textDirection: Directionality.of(context))
          ..layout();
        final fits = painter.width + 18 <= (box.maxWidth - 8) / tabs.length;
        painter.dispose();
        return fits;
      });
      if (fits) {
        return SureSegmentedControl<_View>(
            selected: _view, segments: tabs, onChanged: choose);
      }
      return Wrap(
        spacing: SureSpacing.sm,
        children: [
          for (final tab in tabs)
            SureChip(
                label: tab.label,
                selected: tab.value == _view,
                onSelected: (_) => choose(tab.value))
        ],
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
    var periodLabel = exact.hasReturn && !_coversSelectedPeriod(exact)
        ? _returnDates(exact)
        : l.periodGain;
    double? estimatedRate;
    String? estimateNote;
    if (!_coversSelectedPeriod(full) || !full.hasReturn) {
      final estimate = estimateObservedPortfolioCurve(series);
      if (estimate.length >= 2 &&
          (!exact.hasReturn ||
              estimate.first.day.date.isBefore(exact.days.first.date) ||
              estimate.last.day.date.isAfter(exact.days.last.date))) {
        periodLabel =
            _shortRange(estimate.first.day.date, estimate.last.day.date);
        estimatedRate = estimate.last.rate;
        estimateNote = series.any((days) =>
                days.isEmpty || days.first.date.isAfter(full.days.first.date))
            ? l.performanceObservedAccounts
            : l.performancePartialReturn;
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.titleMedium),
                const SizedBox(height: 2),
                Text(periodLabel,
                    style: theme.bodySmall
                        ?.copyWith(color: palette.textSecondary)),
              ],
            ),
          ),
          if (currency != null && value != null) ...[
            const SizedBox(width: SureSpacing.sm),
            Flexible(
              flex: 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(value,
                      textAlign: TextAlign.end,
                      style: SureMoney.tabular(theme.titleMedium)),
                  if (estimatedRate == null)
                    _returnBadge(exact, currency, hidden,
                        style: theme.labelMedium)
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

  Widget _controls(AppLocalizations l) {
    final year = DateTime.now().year;
    Widget filter<T>(IconData icon, T current, Map<T, String> options,
        ValueChanged<T> select) {
      return PopupMenuButton<T>(
          initialValue: current,
          tooltip: options[current],
          onSelected: select,
          itemBuilder: (_) => [
                for (final e in options.entries)
                  CheckedPopupMenuItem<T>(
                      value: e.key,
                      checked: e.key == current,
                      child: Text(e.value))
              ],
          child: IgnorePointer(
              child: SureChip(
                  leading: Icon(icon,
                      size: 16,
                      color: SureColors.of(context).palette.textSecondary),
                  label: options[current]!)));
    }

    if (_view == _View.performance) {
      // Period selector is rendered cleanly directly under the Performance chart.
      return const SizedBox.shrink();
    }
    return Padding(
        padding: const EdgeInsets.fromLTRB(
            SureSpacing.xl, 0, SureSpacing.xl, SureSpacing.xs),
        child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(spacing: SureSpacing.sm, children: [
              if (_view != _View.performance)
                filter(
                    Icons.layers_outlined,
                    _grouping,
                    {
                      _Grouping.security: l.bySecurity,
                      _Grouping.wallet: l.byWallet,
                      _Grouping.type: l.byType,
                    },
                    _group),
              if (_view != _View.allocation)
                filter(
                    Icons.date_range_outlined,
                    _period,
                    {
                      6: l.performanceRangeToday,
                      7: l.performanceWeekShort,
                      0: l.oneMonth,
                      1: l.threeMonths,
                      2: l.investmentsYearToDate,
                      3: l.oneYear,
                      4: l.allTime,
                      5: l.customDates,
                      for (var y = year - 1; y >= year - 5; y--) y: '$y'
                    },
                    _selectPeriod),
              if (_view == _View.positions && _grouping == _Grouping.security)
                filter(
                    Icons.sort,
                    _sort,
                    {0: l.sortValue, 1: l.sortReturn, 2: l.sortWeight},
                    (v) => setState(() => _sort = v)),
            ])));
  }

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
    return _returnBadge(
      hasReturn ? result : null,
      currency,
      hidden,
      note: hasReturn && !_coversSelectedPeriod(result)
          ? '${l.performancePartialReturn} · ${_returnDates(result)}'
          : null,
      textAlign: TextAlign.start,
      emptyText: l.returnUnavailable,
    );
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
      double? weight}) {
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
            onTap: () => _openPositionDetails(entry, r, report, wallet),
            child: Row(children: [
              Expanded(
                  child: Text(
                      symbol.isEmpty ? l.accountDetailHoldingFallback : symbol,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.titleMedium)),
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
                        l.returnUnavailable,
                        textAlign: TextAlign.end,
                        style: SureMoney.style(context,
                            trend: MoneyTrend.neutral,
                            base: theme.labelMedium),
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
    PeriodReturn? performance,
    PortfolioReport? report,
    InvestmentAccount? wallet,
  ) => _openPositionPage(
    (detailContext) =>
        _positionDetails(detailContext, entry, performance, report, wallet),
  );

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

  Widget _observedDates(
    DateTime start,
    DateTime end,
    TextTheme theme, {
    String? source,
  }) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    child: Text(
      [
        '${_date(start)} – ${_date(end)}',
        if (source != null) source,
      ].join(' · '),
      style: theme.labelSmall,
    ),
  );

  Widget _positionDetails(
    BuildContext detailContext,
    MapEntry<PositionKey, PositionGroup> entry,
    PeriodReturn? r,
    PortfolioReport? report,
    InvestmentAccount? wallet,
  ) {
    final g = entry.value, c = g.currency;
    final l = AppLocalizations.of(detailContext),
        hidden = detailContext.watch<PrivacyProvider>().hidden;
    final theme = Theme.of(detailContext).textTheme;
    final q = g.quantity, cost = g.cost, value = g.value;
    final quote = report?.quoteFor(entry.key, g);
    final partial = quote != null && r?.twr == null
        ? r?.latestVerifiedRun
        : null;
    final source = g.lots
        .where((v) => v.wallet.account.id == quote?.account)
        .firstOrNull
        ?.wallet
        .account
        .name;
    final ops =
        (report?.trades[entry.key] ?? [])
            .where(
              (op) =>
                  wallet == null || op['account']?['id'] == wallet.account.id,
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

    Widget metric(String label, String number) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: theme.bodyMedium)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              number,
              textAlign: TextAlign.end,
              style: SureMoney.tabular(theme.titleSmall),
            ),
          ),
        ],
      ),
    );
    Widget metricWidget(String label, Widget valueChild) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: theme.bodyMedium)),
          const SizedBox(width: 10),
          Expanded(child: valueChild),
        ],
      ),
    );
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

    final result = r?.availableReturn;
    final hasPeriodReturn = result != null && result.hasReturn;
    final fullPeriod = _coversSelectedPeriod(result);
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
                  if (hasPeriodReturn) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          !fullPeriod
                              ? _returnDates(result)
                              : (_period == 4
                                    ? l.positionFullHistoryGain
                                    : l.periodGain),
                          style: theme.bodySmall?.copyWith(
                            color: palette.textSecondary,
                          ),
                        ),
                        _returnBadge(
                          result,
                          c,
                          hidden,
                          note: fullPeriod ? null : l.performancePartialReturn,
                          style: theme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          textAlign: TextAlign.start,
                        ),
                      ],
                    ),
                  ],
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
              ),
            ],
            const SizedBox(height: SureSpacing.lg),
            SureListGroup(
              header: g.lots.length > 1
                  ? l.positionWalletBreakdown(g.lots.length)
                  : g.lots.first.wallet.account.name,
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
            const SizedBox(height: 12),
            // Technical details & operations tucked cleanly in a collapsible section
            Theme(
              data: Theme.of(
                detailContext,
              ).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(horizontal: 4),
                childrenPadding: const EdgeInsets.only(bottom: 8),
                title: Text(
                  l.positionAdvancedDetails,
                  style: theme.labelLarge?.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
                children: [
                  SureListGroup(
                    children: [
                      if (hasPeriodReturn) ...[
                        metricWidget(
                          !fullPeriod
                              ? '${l.periodGain} (${l.performancePartialReturn})'
                              : l.periodGain,
                          _returnBadge(
                            result,
                            c,
                            hidden,
                            style: theme.titleSmall,
                          ),
                        ),
                        _observedDates(
                          result.days.first.date.subtract(
                            const Duration(days: 1),
                          ),
                          result.days.last.date,
                          theme,
                        ),
                      ],
                      if (partial != null && partial.gain != null) ...[
                        metricWidget(
                          l.verifiedPositionGain,
                          _returnBadge(
                            partial,
                            c,
                            hidden,
                            style: theme.titleSmall,
                          ),
                        ),
                        _observedDates(
                          partial.days.first.date.subtract(
                            const Duration(days: 1),
                          ),
                          partial.days.last.date,
                          theme,
                        ),
                      ],
                      if (quote != null) ...[
                        metricWidget(
                          l.positionPriceChange,
                          SureGainBadge(
                            percent: quote.change,
                            hidden: hidden,
                            style: theme.titleSmall,
                          ),
                        ),
                        _observedDates(
                          quote.start,
                          quote.end,
                          theme,
                          source: source,
                        ),
                      ],
                      for (final p in g.lots) ...[
                        if (g.lots.length > 1)
                          metric(
                            '${p.wallet.account.name} · ${l.positionUnitCost}',
                            _apiPrice(p.holding.averageCost, c, hidden),
                          ),
                        if (p.holding.priceDate != null)
                          metric(
                            g.lots.length > 1
                                ? '${p.wallet.account.name} · ${l.quoteDate}'
                                : l.quoteDate,
                            _date(p.holding.priceDate!),
                          ),
                        metric(
                          g.lots.length > 1
                              ? '${p.wallet.account.name} · ${l.positionSnapshotDate}'
                              : l.positionSnapshotDate,
                          _date(p.holding.date),
                        ),
                      ],
                    ],
                  ),
                  if (ops.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    SureListGroup(
                      header: l.periodTrades,
                      children: [
                        for (final op in ops.take(8))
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
                                  case final double fee
                                  when fee.isFinite && fee != 0)
                                '${l.positionTradeFee} · ${_apiPrice(op['fee_decimal'].toString(), op['currency']?.toString() ?? c, hidden)}',
                            ].join(' · '),
                          ),
                      ],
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
      final cb = moneyValue(w.account.cashBalance);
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
              : moneyValue(h.amount);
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
    return [
      if (types.length > 1 && _grouping != _Grouping.type) ...[
        SureSegmentedControl<String>(
            selected: type ?? 'all',
            segments: [
              SureSegment(value: 'all', label: l.commonAll),
              SureSegment(value: 'crypto', label: l.cryptoAccountType),
              SureSegment(value: 'investment', label: l.investmentType)
            ],
            onChanged: (v) =>
                setState(() => _allocationType = v == 'all' ? null : v)),
        const SizedBox(height: SureSpacing.xl),
      ],
      Row(children: [
        Expanded(
          child: Text(
            cashByCurrency.isEmpty
                ? l.investmentsWeightBasis
                : '${l.investmentsWeightBasis} (${cashByCurrency.entries.map((e) => _money(e.value, e.key, hidden)).join(' · ')})',
            style: theme.bodySmall?.copyWith(color: palette.textSecondary),
          ),
        ),
        if (showsTargets && _targetsKey != null)
          FilledButton.tonalIcon(
              onPressed: () => _openSmartDcaSheet(
                    currency: canRebalance ? rows.keys.first : null,
                    items: rows.values.expand((items) => items).toList(),
                    hidden: hidden,
                  ),
              icon: const Icon(Icons.balance_outlined, size: 18),
              label: Text(l.rebalanceShort)),
      ]),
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
            CashFlowDonutChart(
                size: 164,
                strokeWidth: 12,
                onSegmentTap: open,
                hidden: hidden,
                semanticLabel: '${l.investmentsAllocation} · ${e.key}',
                segments: [
                  for (var i = 0; i < items.length; i++)
                    DonutSegment(
                        value: items[i].value, color: colors[i % colors.length])
                ],
                center: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(l.chartTotal,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelMedium),
                  Text(_money(total, e.key, hidden),
                      textAlign: TextAlign.center,
                      style: SureMoney.tabular(theme.titleMedium)),
                ])),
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
              if (summary.top1Label != null)
                Text(
                  'Top 1 (${summary.top1Label}): ${_ratio(summary.top1Weight, hidden)}',
                  style: theme.bodySmall?.copyWith(color: palette.textSecondary),
                ),
              if (summary.holdingCount >= 3)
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
          if (hasAlert) ...[
            const SizedBox(height: SureSpacing.xs),
            Text(
              summary.highSingleConcentration
                  ? l.concentrationSingleAlert(
                      summary.top1Label ?? '',
                      _ratio(summary.top1Weight, hidden),
                    )
                  : l.concentrationTop3Alert(
                      _ratio(summary.top3Weight, hidden),
                    ),
              style: theme.bodySmall?.copyWith(color: palette.warning),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openSmartDcaSheet({
    required String? currency,
    required List<_AllocationItem> items,
    required bool hidden,
  }) async {
    final values = <String, double>{
      for (final item in items) item.ticker: item.value,
    };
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
                    const SizedBox(height: SureSpacing.xs),
                    Text(
                      l.rebalanceSubtitle,
                      style: theme.bodySmall
                          ?.copyWith(color: palette.textSecondary),
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        onPressed: () async {
                          await _editTargets(values.keys);
                          if (sheetContext.mounted) setSheetState(() {});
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
      return _openPositionDetails(
          position, performance(position), report, null);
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
                              wallet: wallet, performance: performance(position)),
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
        for (final lot in group.lots) dayOf(lot.holding.date),
    ]..sort();
    if (holdingDates.any((date) => date.isAfter(today))) return null;
    final cashDates = [
      for (final account in cashAccounts)
        if (account.balanceDate case final date?)
          if (!dayOf(date).isAfter(today)) dayOf(date),
    ]..sort();
    final date = holdingDates.lastOrNull ??
        (_includeCash ? cashDates.lastOrNull : null);
    var total = value;
    var partialCash = false;
    var hasCash = false;
    if (_includeCash) {
      for (final account in cashAccounts) {
        final cents = account.cashBalanceCents;
        final amount = cents == null
            ? moneyValue(account.cashBalance)
            : cents / minorScale(currency);
        final balanceDate = account.balanceDate;
        if (amount != null &&
            balanceDate != null &&
            dayOf(balanceDate) == date) {
          total += amount;
          hasCash = true;
        } else {
          partialCash = true;
        }
      }
    }
    if (groups.isEmpty && partialCash && !hasCash) return null;

    return (
      value: total,
      caption: [
        l.portfolioCurrentValue,
        if (date != null) _shortRange(holdingDates.firstOrNull ?? date, date),
        if (partialCash) l.portfolioPartialCash,
      ].join(' · '),
    );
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
      // Single compact filter bar (wallet selector + type chips)
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            if (visible.length > 1)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: SureSpacing.sm),
                child: PopupMenuButton<String>(
                  initialValue: scope?.account.id ?? '',
                  onSelected: (id) => setState(
                      () => _performanceWallet = id.isEmpty ? null : id),
                  itemBuilder: (_) => [
                    CheckedPopupMenuItem<String>(
                      value: '',
                      checked: scope == null,
                      child: Text(l.performanceScope),
                    ),
                    for (final w in visible)
                      CheckedPopupMenuItem<String>(
                        value: w.account.id,
                        checked: scope?.account.id == w.account.id,
                        child: Text(w.account.name),
                      ),
                  ],
                  child: IgnorePointer(
                    child: SureChip(
                      leading: Icon(Icons.account_balance_wallet_outlined,
                          size: 15, color: palette.textSecondary),
                      label: scope?.account.name ?? l.performanceScope,
                    ),
                  ),
                ),
              ),
            if (types.length > 1) ...[
              for (final entry in [
                ('all', l.commonAll),
                ('crypto', l.cryptoAccountType),
                ('investment', l.investmentType),
              ])
                Padding(
                  padding:
                      const EdgeInsetsDirectional.only(end: SureSpacing.sm),
                  child: SureChip(
                    label: entry.$2,
                    selected: (type ?? 'all') == entry.$1,
                    onSelected: (_) => setState(() {
                      _performanceType = entry.$1 == 'all' ? null : entry.$1;
                      _performanceWallet = null;
                    }),
                  ),
                ),
            ],
          ],
        ),
      ),
      const SizedBox(height: SureSpacing.md),
      Row(
        children: [
          Expanded(
            child: SureSegmentedControl<bool>(
              selected: _rateCurve,
              onChanged: (v) => setState(() => _rateCurve = v),
              segments: [
                SureSegment(value: false, label: l.performanceValue),
                SureSegment(value: true, label: l.chartReturn),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: SureSpacing.xs),
      SwitchListTile.adaptive(
        title: Text(l.includeCash,
            style: Theme.of(context).textTheme.bodyMedium),
        dense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: SureSpacing.xs),
        value: _includeCash,
        onChanged: _setIncludeCash,
      ),
      if (_overlappingReports.contains(range))
        Text(l.performanceCachedData,
            style: Theme.of(context)
                .textTheme
                .labelSmall
                ?.copyWith(color: palette.textSecondary)),
      for (final c in currencies)
        Builder(builder: (context) {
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
          final r = combineSeriesUnion(series);
          if (r.days.isEmpty) {
            if (current != null) {
              final theme = Theme.of(context).textTheme;
              return SureCard(
                margin: const EdgeInsets.only(top: SureSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(valueLabel, style: theme.labelLarge),
                    Text(_money(current.value, c, hidden),
                        style: SureMoney.tabular(theme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w600))),
                    Text(current.caption,
                        style: theme.bodySmall
                            ?.copyWith(color: palette.textSecondary)),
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
            if (report == null) return const SizedBox.shrink();
            return ListTile(
              title: Text(c),
              subtitle: Text(investedOnly
                  ? l.performanceMissingHoldingsHistory
                  : l.coverageIncomplete),
            );
          }
          String cash(int? n) =>
              _money(n == null ? null : n / minorScale(c), c, hidden);
          final years = r.days.map((d) => d.date.year).toSet();
          final first = r.days.first.date, last = r.days.last.date;
          final valueCoverage = _rateCurve
              ? const <DateTime, PortfolioValueCoverage>{}
              : partialPortfolioValueDates(r.days.map((d) => d.date), series);
          final partialDateLabels = valueCoverage.map((date, coverage) {
            final oldest = coverage.oldestCarriedClose;
            if (oldest == null) {
              return MapEntry(date, '${_date(date)} · ${l.portfolioPartialValue}');
            }
            final format = oldest.year == date.year
                ? DateFormat.MMMd(_locale)
                : DateFormat.yMMMd(_locale);
            final dates =
                l.portfolioMixedDates(format.format(oldest), format.format(date));
            return MapEntry(
                date,
                coverage.missingAccount
                    ? '$dates · ${l.portfolioPartialValue}'
                    : dates);
          });
          int? cashAtClose;
          if (_includeCash && !_rateCurve && current == null && report != null) {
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
          final expected = range.$2.difference(range.$1 ?? first).inDays + 1;
          final partial = r.gain == null || r.twr == null;
          final coversPeriod = r.coversPeriod(range.$1, range.$2);
          final incomplete = missingHistory || !coversPeriod || partial;
          final changingScope = series
              .any((days) => days.isEmpty || days.first.date.isAfter(first));
          final estimateObservedAccounts =
              _rateCurve && incomplete && (investedOnly || changingScope);
          var estimate = const <ReturnPoint>[];
          if (estimateObservedAccounts) {
            estimate = estimateObservedPortfolioCurve(series);
          } else if (_rateCurve && r.twr == null) {
            estimate = r.estimateCurve();
          }
          final useEstimatedCurve = estimate.length >= 2 ||
              (estimateObservedAccounts && estimate.isNotEmpty);
          final chartPoints = useEstimatedCurve
              ? estimate
              : _rateCurve && partial && r.partialReturn.days.isNotEmpty
                  ? r.partialReturn.points
                  : r.points;
          final verified = chartPoints.where((p) => p.rate != null).lastOrNull;
          final affected = <(String, DateTime)>[];
          for (var index = 0; index < accounts.length; index++) {
            final unchecked = series[index].where((day) => !day.verified).firstOrNull;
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
          final historyDetails = incomplete
              ? IconButton(
                  key: const ValueKey('portfolio-history-details'),
                  icon: Icon(Icons.info_outline, color: palette.textSecondary),
                  tooltip: l.performanceHistoryDetails,
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    useSafeArea: true,
                    showDragHandle: true,
                    builder: (context) => SafeArea(
                      top: false,
                      child: ListView(
                        shrinkWrap: true,
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                        children: [
                          Text(l.performanceHistoryDetails, style: theme.titleMedium),
                          const SizedBox(height: SureSpacing.sm),
                          if (missingHistory)
                            Text(
                              investedOnly
                                  ? l.performanceMissingHoldingsHistory
                                  : l.performanceMissingPortfolioHistory,
                            ),
                          if (useEstimatedCurve)
                            Text(l.performanceCoverage(
                                estimate.length, expected))
                          else if (r.days.length < expected)
                            Text(l.performanceCoverage(r.days.length, expected)),
                          Text(
                            '${_date(coveredFrom)} – ${_date(coveredThrough)} · $c',
                            style: theme.bodySmall,
                          ),
                          if (useEstimatedCurve && changingScope)
                            Text(l.performanceObservedAccounts,
                                style: theme.bodySmall)
                          else if (useEstimatedCurve)
                            Text(l.performancePartialReturn, style: theme.bodySmall)
                          else if (hasPartialResult) ...[
                            Text(
                              '${l.performancePartialReturn} · ${_returnDates(result)}',
                              style: theme.bodySmall,
                            ),
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: _returnBadge(result, c, hidden,
                                  textAlign: TextAlign.start),
                            ),
                          ],
                          if (!useEstimatedCurve &&
                              verified != null &&
                              verified.day.date != last)
                            Text(
                              l.performanceLastVerified(_date(verified.day.date)),
                              style: theme.bodySmall,
                            ),
                          for (final (name, day) in affected)
                            Text(
                              l.performanceCheckAccount(name, _date(day)),
                              style: theme.bodySmall,
                            ),
                        ],
                      ),
                    ),
                  ),
                )
              : null;
          return SureCard(
              margin: const EdgeInsets.only(top: SureSpacing.md),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (hasFullResult ||
                        (incomplete && (!useEstimatedCurve || hidden))) ...[
                      Row(
                        children: [
                          Expanded(
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: _returnBadge(
                                hasFullResult
                                    ? r
                                    : (hasPartialResult ? result : null),
                                c,
                                hidden,
                                note: !hasFullResult && hasPartialResult
                                    ? '${l.performancePartialReturn} · ${_returnDates(result)}'
                                    : null,
                                style: (hasFullResult || hasPartialResult)
                                    ? theme.titleSmall
                                    : null,
                                textAlign: TextAlign.start,
                                emptyText: l.returnUnavailable,
                              ),
                            ),
                          ),
                          if (historyDetails != null) historyDetails,
                        ],
                      ),
                      const SizedBox(height: SureSpacing.sm),
                    ],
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
                          estimatedRange: useEstimatedCurve ? range : null,
                          connectEstimatedGaps: !estimateObservedAccounts,
                          headerAction:
                              useEstimatedCurve ? historyDetails : null,
                          valueLabel: valueLabel,
                          headline: current,
                          partialDateLabels: partialDateLabels,
                          carriedDates: {
                            for (final entry in valueCoverage.entries)
                              if (entry.value.oldestCarriedClose != null)
                                entry.key,
                          },
                          rate: _rateCurve,
                          currency: c,
                          scale: minorScale(c),
                          locale: _locale)
                    else
                      Text('••••', style: theme.headlineMedium),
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
                    if (_period == 4 || _period >= 1900 || _period == 2) ...[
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
                              subtitle: Text(y.gain == null && y.hasEstimatedReturn
                                  ? _shortRange(y.partialReturn.days.first.date,
                                      y.partialReturn.days.last.date)
                                  : '${l.netContributions}: ${cash(y.deposits)}'),
                              trailing: _returnBadge(y.availableReturn, c, hidden,
                                  style: theme.titleSmall));
                        }),
                    ],
                  ]));
        }),
      if (status != null) status,
      _performancePeriods(l),
    ];
  }

  Widget _performancePeriods(AppLocalizations l) {
    final year = DateTime.now().year;
    final palette = SureColors.of(context).palette;
    final quickPeriods = <(int, String)>[
      (6, l.performanceRangeToday),
      (7, l.performanceWeekShort),
      (0, '1M'),
      (1, '3M'),
      (2, l.performanceRangeYtd),
      (3, l.performanceYearShort),
      (4, l.allTime),
    ];
    final extraPeriods = {
      5: l.customDates,
      for (var y = year - 1; y >= year - 5; y--) y: '$y'
    };
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: SureSpacing.md),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final p in quickPeriods)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                          end: 2),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => _selectPeriod(p.$1),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 6),
                          decoration: BoxDecoration(
                            color: _period == p.$1
                                ? palette.surfaceInset
                                : Colors.transparent,
                            borderRadius:
                                BorderRadius.circular(8),
                          ),
                          child: Text(
                            p.$2,
                            style: theme.labelMedium?.copyWith(
                              fontWeight: _period == p.$1
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: _period == p.$1
                                  ? palette.textPrimary
                                  : palette.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          PopupMenuButton<int>(
            tooltip: l.navMore,
            onSelected: _selectPeriod,
            itemBuilder: (_) => [
              for (final p in extraPeriods.entries)
                CheckedPopupMenuItem<int>(
                  checked: p.key == _period,
                  value: p.key,
                  child: Text(p.value),
                )
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: 6, vertical: 6),
              child: Icon(
                Icons.date_range_outlined,
                size: 17,
                color: extraPeriods.containsKey(_period)
                    ? palette.textPrimary
                    : palette.textSecondary,
              ),
            ),
          ),
        ],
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
