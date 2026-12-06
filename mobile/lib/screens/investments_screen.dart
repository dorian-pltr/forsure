import '../widgets/sure_status.dart';
import '../widgets/sure_select_field.dart';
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
import '../providers/auth_provider.dart';
import '../providers/privacy_provider.dart';
import '../models/account.dart';
import '../models/account_holding.dart';
import '../services/api_config.dart';
import '../services/cache_repository.dart';
import '../services/investments_service.dart';
import '../theme/sure_spacing.dart';
import '../utils/money_masker.dart';
import '../utils/finance_display.dart';

import '../widgets/sure_card.dart';
import '../widgets/sure_return_text.dart';
import '../widgets/sure_skeleton.dart';
import '../widgets/sure_list_group.dart';
import '../widgets/sure_icon.dart';
import '../widgets/sure_chip.dart';
import '../theme/sure_colors.dart';
import '../widgets/money_text.dart';
import '../widgets/sure_segmented_control.dart';

enum _View { positions, allocation, performance }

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
  Future<PortfolioReport>? _history;
  final _recentReports = <(DateTime?, DateTime), PortfolioReport>{};
  final _expandedWallets = <String>{};
  int _revision = 0;
  bool _byWallet = false, _rateCurve = false;
  String? _allocationType;
  bool _includeCash = true;
  String? _performanceWallet;
  String? _performanceType;
  int _sort = 0;
  final _selectedSlices = <(String, bool, String?), String?>{};
  DateTimeRange? _custom;
  final _targets = <String, double>{};
  _View _view = _View.positions;
  int _period = 0;

  @override
  void initState() {
    super.initState();
    _positions = _loadPositions();
    _hydratePositionsFromDisk();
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
      if (decoded.isNotEmpty && _cachedPositions == null) {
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
      maxAge: CacheTtls.defaultMaxAge,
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

  Future<List<InvestmentAccount>> _loadPositions() async {
    final result = await _service.positions(await _token());
    _cachedPositions = result;
    _lastPositionsAt = DateTime.now();
    unawaited(_persistPositionsToDisk(result));
    return result;
  }

  Future<void> refreshIfStale() async {
    if (_isRefreshing) return;
    if (_lastPositionsAt == null ||
        DateTime.now().difference(_lastPositionsAt!) > _staleAfter) {
      await _refresh();
    }
  }

  Future<void> _refresh() async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    final next = _loadPositions();
    setState(() {
      _revision++;
      _recentReports.clear();
      _positions = next;
      _history = null;
    });
    try {
      await next;
    } catch (_) {
      // The FutureBuilder displays the error and the retry action.
    } finally {
      _isRefreshing = false;
    }
  }

  Future<void> _loadTargets() async {
    final key = _targetsKey;
    if (key == null) return;
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _byWallet = preferences.getBool('$key.wallet') ?? false;
        _includeCash = preferences.getBool('$key.cash') ?? true;
      });
      final text = preferences.getString(key);
      if (text == null || !mounted) return;
      final targets = _parseTargets(text);
      if (targets != null) setState(() => _targets.addAll(targets));
    } catch (_) {
      // The positions are independent of this optional personal preference.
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

  Future<void> _editTargets() async {
    final key = _targetsKey;
    if (key == null) return;
    final l = AppLocalizations.of(context);
    final initialValue = _targets.entries
        .map((entry) => '${entry.key}=${entry.value}')
        .join('\n');
    final form = GlobalKey<FormState>();
    String? saved;
    final text = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.investmentsTargets),
        content: Form(
          key: form,
          child: TextFormField(
            initialValue: initialValue,
            onSaved: (value) => saved = value,
            keyboardType: TextInputType.multiline,
            minLines: 3,
            maxLines: 6,
            decoration: InputDecoration(labelText: l.investmentsTargetFormat),
            validator: (value) => _parseTargets(value ?? '') == null
                ? l.investmentsInvalidTargets
                : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                form.currentState!.save();
                Navigator.pop(context, saved);
              }
            },
            child: Text(l.commonSave),
          ),
        ],
      ),
    );
    if (text == null || !mounted) return;
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!await preferences.setString(key, text)) {
        throw const InvestmentLoadException();
      }
      if (!mounted) return;
      setState(() {
        _targets
          ..clear()
          ..addAll(_parseTargets(text)!);
      });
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
    return Scaffold(
      appBar: AppBar(
        title: Text(l.investmentsTitle),
        actions: widget.appBarActions ??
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
            ],
      ),
      body: FutureBuilder<List<InvestmentAccount>>(
        future: _positions,
        builder: (context, snapshot) {
          final accounts = snapshot.data ?? _cachedPositions;
          if (snapshot.connectionState != ConnectionState.done &&
              accounts == null) {
            return const SureLoading();
          }
          if (snapshot.hasError && accounts == null) {
            return _error(l, snapshot.error, _refresh);
          }
          if (accounts == null || accounts.isEmpty) {
            return SureStatus(
                title: l.investmentsNoAccounts,
                icon: Icons.account_balance_wallet_outlined);
          }
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    SureSpacing.xl, SureSpacing.xs, SureSpacing.xl, SureSpacing.lg),
                child: _viewSelector(l),
              ),
              _controls(l),
              Expanded(
                  child: _view == _View.allocation
                      ? _allocation(accounts, l, hidden)
                      : FutureBuilder<PortfolioReport>(
                          future: _history ??= _loadHistory(accounts),
                          builder: (context, snap) {
                            final range = _range();
                            final cachedForRange = _recentReports[range];
                            final isPeriodLoading =
                                snap.connectionState != ConnectionState.done &&
                                    cachedForRange == null;
                            final report = cachedForRange ?? snap.data;
                            final status = snap.hasError && report == null
                                ? _error(l, snap.error,
                                    () => setState(() => _history = null))
                                : isPeriodLoading &&
                                        report == null &&
                                        !_isRefreshing
                                    ? const SureLoading()
                                    : const SizedBox.shrink();
                            return RefreshIndicator(
                                onRefresh: _refresh,
                                child: ListView(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    padding: _scrollPadding(SureSpacing.xl),
                                    children: [
                                      status,
                                      if (_view == _View.positions)
                                        ..._positionList(
                                            accounts, l, hidden, report,
                                            isLoading: isPeriodLoading &&
                                                !_isRefreshing)
                                      else if (report != null)
                                        ..._performanceView(
                                            accounts, l, hidden, report,
                                            isLoading: isPeriodLoading &&
                                                !_isRefreshing)
                                    ]));
                          })),
            ],
          );
        },
      ),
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
      if (fits)
        return SureSegmentedControl<_View>(
            selected: _view, segments: tabs, onChanged: choose);
      return Wrap(spacing: 6, children: [
        for (final tab in tabs)
          SureChip(
              label: tab.label,
              selected: tab.value == _view,
              onSelected: (_) => choose(tab.value))
      ]);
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
      0 => (back(1), today),
      1 => (back(3), today),
      2 => (DateTime.utc(today.year), today),
      3 => (back(12), today),
      4 => (null, today),
      5 => (dayOf(_custom!.start), dayOf(_custom!.end)),
      _ => (DateTime.utc(_period), DateTime.utc(_period, 12, 31))
    };
  }

  Future<PortfolioReport> _loadHistory(List<InvestmentAccount> wallets) async {
    final range = _range();
    final cached = _recentReports[range];
    if (cached != null) return cached;
    final revision = _revision;
    final report = await _service.report(
        wallets, await _token(), range.$1, range.$2,
        cancelled: () => !mounted || revision != _revision);
    if (mounted && revision == _revision) {
      if (_recentReports.length >= 6) {
        _recentReports.remove(_recentReports.keys.first);
      }
      _recentReports[range] = report;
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

  Future<void> _group(bool wallet) async {
    setState(() => _byWallet = wallet);
    if (_targetsKey != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('$_targetsKey.wallet', wallet);
    }
  }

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
  String _estimatedLabel(AppLocalizations l) =>
      l.localeName.startsWith('fr') ? 'Estimé' : 'Estimated';

  Widget _returnWidget(
    PeriodReturn? r,
    String c,
    bool hidden, {
    double? positionValue,
    bool allowEstimated = false,
    String? prefix,
    TextStyle? style,
    TextAlign textAlign = TextAlign.end,
    bool pill = false,
    bool isLoading = false,
    double skeletonWidth = 96,
    String emptyText = '—',
  }) {
    final gain = r?.gain ?? (allowEstimated ? r?.estimatedGain : null);
    final twr = r?.twr ?? (allowEstimated ? r?.estimatedTwr : null);
    final hideContradictoryMicroTwr = positionValue != null &&
        positionValue < 5.0 &&
        gain != null &&
        twr != null &&
        gain != 0 &&
        twr != 0 &&
        (gain < 0) != (twr < 0);
    final amountVal = gain == null ? null : gain / minorScale(c);
    final amountStr = amountVal == null
        ? null
        : '${!hidden && gain! > 0 ? "+" : ""}${_money(amountVal, c, hidden)}';
    final percentVal = (twr != null && !hideContradictoryMicroTwr) ? twr : null;
    final percentStr = percentVal == null
        ? null
        : '${!hidden && percentVal > 0 ? "+" : ""}${_ratio(percentVal, hidden)}';
    return SureReturnText(
      amount: amountVal,
      amountText: amountStr,
      percent: percentVal,
      percentText: percentStr,
      prefix: prefix,
      hidden: hidden,
      style: style,
      textAlign: textAlign,
      pill: pill,
      isLoading: isLoading,
      skeletonWidth: skeletonWidth,
      emptyText: emptyText,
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
      final quick = {
        0: l.oneMonth,
        1: l.threeMonths,
        3: l.oneYear,
        4: l.allTime
      };
      final others = {
        2: l.investmentsYearToDate,
        5: l.customDates,
        for (var y = year - 1; y >= year - 5; y--) y: '$y'
      };
      return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(
              SureSpacing.xl, 0, SureSpacing.xl, SureSpacing.xs),
          child: Row(children: [
            for (final p in quick.entries)
              Padding(
                  padding: const EdgeInsetsDirectional.only(end: SureSpacing.sm),
                  child: SureChip(
                      label: p.value,
                      selected: _period == p.key,
                      onSelected: (_) => _selectPeriod(p.key))),
            PopupMenuButton<int>(
                tooltip: l.navMore,
                onSelected: _selectPeriod,
                itemBuilder: (_) => [
                      for (final p in others.entries)
                        CheckedPopupMenuItem<int>(
                            checked: p.key == _period,
                            value: p.key,
                            child: Text(p.value))
                    ],
                child: IgnorePointer(
                    child: SureChip(
                        label: others[_period] ?? l.navMore,
                        selected: others.containsKey(_period),
                        leading:
                            const Icon(Icons.date_range_outlined, size: 16)))),
          ]));
    }
    return Padding(
        padding: const EdgeInsets.fromLTRB(
            SureSpacing.xl, 0, SureSpacing.xl, SureSpacing.xs),
        child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Wrap(spacing: SureSpacing.md, runSpacing: SureSpacing.sm, children: [
              if (_view != _View.performance)
                filter(Icons.layers_outlined, _byWallet,
                    {false: l.bySecurity, true: l.byWallet}, _group),
              if (_view != _View.allocation)
                filter(
                    Icons.date_range_outlined,
                    _period,
                    {
                      0: l.oneMonth,
                      1: l.threeMonths,
                      2: l.investmentsYearToDate,
                      3: l.oneYear,
                      4: l.allTime,
                      5: l.customDates,
                      for (var y = year - 1; y >= year - 5; y--) y: '$y'
                    },
                    _selectPeriod),
              if (_view == _View.positions && !_byWallet)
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
    if (_byWallet) {
      final theme = Theme.of(context).textTheme;
      final palette = SureColors.of(context).palette;
      for (final w in wallets) {
        final c = w.account.currency,
            days = report?.wallets[(
              account: w.account.id,
              currency: w.account.currency
            )];
        final full = days == null ? null : PeriodReturn(days);
        final hasStrict = full != null && (full.gain != null || full.twr != null);
        final verifiedFallback =
            full != null && !hasStrict ? full.latestVerifiedRun : null;
        final useEstimatedFull = full != null &&
            !hasStrict &&
            full.hasEstimatedReturn &&
            full.days.isNotEmpty &&
            (verifiedFallback == null ||
                full.days.length > verifiedFallback.days.length);
        final hasFallback = !hasStrict &&
            !useEstimatedFull &&
            verifiedFallback != null &&
            (verifiedFallback.gain != null || verifiedFallback.twr != null) &&
            verifiedFallback.days.isNotEmpty;
        final displayReturn = hasFallback ? verifiedFallback : full;
        final periodLabel = useEstimatedFull
            ? '${_estimatedLabel(l)} · ${DateFormat.MMMd(_locale).format(full.days.first.date.subtract(const Duration(days: 1)))} – ${DateFormat.MMMd(_locale).format(full.days.last.date)}'
            : hasFallback
                ? '${DateFormat.MMMd(_locale).format(verifiedFallback.days.first.date.subtract(const Duration(days: 1)))} – ${DateFormat.MMMd(_locale).format(verifiedFallback.days.last.date)}'
                : l.periodGain;
        final expanded = _expandedWallets.contains(w.account.id);
        assets.add(SureCard(
            margin: const EdgeInsets.only(bottom: SureSpacing.md),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            onTap: () => setState(() {
                  if (expanded) {
                    _expandedWallets.remove(w.account.id);
                  } else {
                    _expandedWallets.add(w.account.id);
                  }
                }),
            child: Row(children: [
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(w.account.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.titleMedium),
                    const SizedBox(height: 2),
                    Text(periodLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.bodySmall
                            ?.copyWith(color: palette.textSecondary)),
                  ])),
              const SizedBox(width: SureSpacing.md),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                    Text(_masked(displayBalance(context, w.account), hidden),
                        textAlign: TextAlign.end,
                        style: SureMoney.tabular(theme.titleMedium)),
                    _returnWidget(
                      displayReturn,
                      c,
                      hidden,
                      allowEstimated: useEstimatedFull,
                      style: theme.labelMedium,
                      isLoading: isLoading,
                      skeletonWidth: 108,
                    ),
                  ])),
              const SizedBox(width: 5),
              Icon(
                  expanded
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  size: 20,
                  color: palette.textSubdued),
            ])));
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
                        _positionTile(e, l, hidden, report,
                            wallet: w, isLoading: isLoading),
                  ])));
        }
      }
    } else {
      for (final e in byCurrency.entries) {
        final subtotal =
            PositionGroup.sumComplete(e.value.map((x) => x.value.value));
        final complete = wallets.every((w) => w.positions != null);
        assets.add(SureCard(
            margin: const EdgeInsets.only(bottom: 12),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${l.positionValue} · ${e.key}',
                  style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 4),
              Text(_money(complete ? subtotal : null, e.key, hidden),
                  style: SureMoney.tabular(
                      Theme.of(context).textTheme.headlineMedium))
            ])));
        final returns = {
          for (final p in e.value)
            p.key: combineSeriesUnion(report?.securities[p.key] ?? [])
        };
        double score(MapEntry<PositionKey, PositionGroup> p) => _sort == 1
            ? (returns[p.key]?.twr ??
                returns[p.key]?.estimatedTwr ??
                report?.quoteFor(p.key, p.value)?.change ??
                double.negativeInfinity)
            : p.value.value ?? double.negativeInfinity;
        e.value.sort((a, b) => score(b).compareTo(score(a)));
        for (final p in e.value) {
          assets.add(_positionTile(p, l, hidden, report,
              performance: returns[p.key],
              isLoading: isLoading,
              weight: complete &&
                      subtotal != null &&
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

  Widget _positionTile(MapEntry<PositionKey, PositionGroup> entry,
      AppLocalizations l, bool hidden, PortfolioReport? report,
      {InvestmentAccount? wallet,
      PeriodReturn? performance,
      double? weight,
      bool isLoading = false}) {
    final g = entry.value, c = g.currency;
    final walletData = wallet == null
        ? null
        : report?.positionWallets[(wallet.account.id, entry.key)];
    final r = wallet == null
        ? performance
        : (walletData == null ? null : PeriodReturn(walletData));
    final value = g.value;
    final symbol =
        g.lots.first.holding.ticker?.replaceFirst('CRYPTO:', '') ?? g.name;
    final hasStrict = r != null && (r.gain != null || r.twr != null);
    final useEstimated =
        r != null && !hasStrict && r.hasEstimatedReturn;
    final quote = (!hasStrict && !useEstimated)
        ? report?.quoteFor(entry.key, g)
        : null;
    final theme = Theme.of(context).textTheme;
    final palette = SureColors.of(context).palette;
    return Semantics(
        button: true,
        child: SureCard(
            key: ValueKey((wallet?.account.id, entry.key)),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            onTap: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                showDragHandle: true,
                backgroundColor: palette.surface,
                builder: (sheetContext) =>
                    _positionDetails(sheetContext, entry, r, report, wallet)),
            child: Row(children: [
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(symbol,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.titleMedium),
                    if (g.name != symbol)
                      Text(g.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.bodySmall
                              ?.copyWith(color: palette.textSecondary)),
                  ])),
              const SizedBox(width: 8),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                    Text(_money(value, c, hidden),
                        textAlign: TextAlign.end,
                        style: SureMoney.tabular(theme.titleMedium)),
                    if (isLoading)
                      const Padding(
                        padding: EdgeInsets.only(top: 3),
                        child: SureSkeleton.box(width: 104, height: 15),
                      )
                    else if (hasStrict || useEstimated)
                      _returnWidget(
                        r,
                        c,
                        hidden,
                        positionValue: value,
                        allowEstimated: useEstimated,
                        prefix: useEstimated ? '~' : null,
                        style: theme.labelMedium,
                        emptyText: l.returnUnavailable,
                      )
                    else if (quote != null)
                      SureReturnText(
                        percent: quote.change,
                        percentText:
                            '${!hidden && quote.change > 0 ? "+" : ""}${_ratio(quote.change, hidden)}',
                        prefix: '${l.priceChangeShort} ',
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

  Widget _observedDates(DateTime start, DateTime end, TextTheme theme,
          {String? source}) =>
      Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Text(
              ['${_date(start)} – ${_date(end)}', if (source != null) source]
                  .join(' · '),
              style: theme.labelSmall));

  Widget _positionDetails(
      BuildContext sheetContext,
      MapEntry<PositionKey, PositionGroup> entry,
      PeriodReturn? r,
      PortfolioReport? report,
      InvestmentAccount? wallet) {
    final g = entry.value, c = g.currency;
    final l = AppLocalizations.of(sheetContext),
        hidden = sheetContext.watch<PrivacyProvider>().hidden;
    final theme = Theme.of(sheetContext).textTheme;
    final q = g.quantity, cost = g.cost, value = g.value;
    final quote = report?.quoteFor(entry.key, g);
    final partial =
        quote != null && r?.twr == null ? r?.latestVerifiedRun : null;
    final source = g.lots
        .where((v) => v.wallet.account.id == quote?.account)
        .firstOrNull
        ?.wallet
        .account
        .name;
    final ops = (report?.trades[entry.key] ?? [])
        .where(
            (op) => wallet == null || op['account']?['id'] == wallet.account.id)
        .toList()
      ..sort((a, b) => b['date'].compareTo(a['date']) as int);
    String quantity(String raw) {
      final n = double.tryParse(raw);
      return _masked(
          n == null
              ? raw
              : NumberFormat('#,##0.########', l.localeName).format(n),
          hidden);
    }

    Widget metric(String label, String number) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(label, style: theme.bodyMedium)),
          const SizedBox(width: 10),
          Expanded(
              child: Text(number,
                  textAlign: TextAlign.end,
                  style: SureMoney.tabular(theme.titleSmall)))
        ]));
    Widget metricWidget(String label, Widget valueChild) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(label, style: theme.bodyMedium)),
          const SizedBox(width: 10),
          Expanded(child: valueChild)
        ]));
    final unrealizedVal =
        cost != null && value != null ? value - cost : null;
    return DraggableScrollableSheet(
        expand: false,
        initialChildSize: .82,
        minChildSize: .42,
        maxChildSize: 1,
        builder: (context, scroll) => SafeArea(
            top: false,
            child: ListView(
                controller: scroll,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: Text(g.name, style: theme.titleLarge)),
                    IconButton(
                        tooltip: l.commonClose,
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close))
                  ]),
                  const SizedBox(height: 12),
                  SureListGroup(children: [
                    metric(l.chartMarketValue, _money(value, c, hidden)),
                    if (r?.gain != null ||
                        r?.twr != null ||
                        r?.hasEstimatedReturn == true ||
                        quote == null) ...[
                      metricWidget(
                        r?.gain == null && r?.hasEstimatedReturn == true
                            ? '${l.periodGain} (${_estimatedLabel(l)})'
                            : l.periodGain,
                        _returnWidget(r, c, hidden,
                            allowEstimated: r?.gain == null && r?.twr == null,
                            prefix:
                                r?.gain == null && r?.hasEstimatedReturn == true
                                    ? '~'
                                    : null,
                            style: theme.titleSmall),
                      ),
                      if (r != null &&
                          (r.gain != null || r.hasEstimatedReturn) &&
                          r.days.isNotEmpty)
                        _observedDates(
                            r.days.first.date.subtract(const Duration(days: 1)),
                            r.days.last.date,
                            theme),
                    ],
                    if (partial != null && partial.gain != null) ...[
                      metricWidget(
                        l.verifiedPositionGain,
                        _returnWidget(partial, c, hidden,
                            style: theme.titleSmall),
                      ),
                      _observedDates(
                          partial.days.first.date
                              .subtract(const Duration(days: 1)),
                          partial.days.last.date,
                          theme),
                    ],
                    if (quote != null) ...[
                      metricWidget(
                        l.positionPriceChange,
                        SureReturnText(
                          percent: quote.change,
                          percentText:
                              '${!hidden && quote.change > 0 ? "+" : ""}${_ratio(quote.change, hidden)}',
                          hidden: hidden,
                          style: theme.titleSmall,
                        ),
                      ),
                      _observedDates(quote.start, quote.end, theme,
                          source: source),
                    ]
                  ]),
                  const SizedBox(height: 16),
                  SureListGroup(header: l.positionAcquisition, children: [
                    metric(
                        l.positionUnitCost,
                        _money(
                            q != null && q > 0 && cost != null
                                ? cost / q
                                : null,
                            c,
                            hidden)),
                    metric(l.costBasis, _money(cost, c, hidden)),
                    metricWidget(
                      l.unrealized,
                      SureReturnText(
                        amount: unrealizedVal,
                        amountText: unrealizedVal == null
                            ? null
                            : '${!hidden && unrealizedVal > 0 ? "+" : ""}${_money(unrealizedVal, c, hidden)}',
                        hidden: hidden,
                        style: theme.titleSmall,
                      ),
                    )
                  ]),
                  for (final p in g.lots) ...[
                    const SizedBox(height: 16),
                    SureListGroup(header: p.wallet.account.name, children: [
                      metric(l.positionUnits, quantity(p.holding.quantity)),
                      if (g.lots.length > 1)
                        metric(l.positionUnitCost,
                            _apiPrice(p.holding.averageCost, c, hidden)),
                      metric(
                          l.lastPrice, _apiPrice(p.holding.price, c, hidden)),
                      if (p.holding.priceDate != null)
                        metric(l.quoteDate, _date(p.holding.priceDate!)),
                      metric(l.positionSnapshotDate, _date(p.holding.date))
                    ])
                  ],
                  if (ops.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    SureListGroup(header: l.periodTrades, children: [
                      for (final op in ops.take(8))
                        SureListRow(
                            title: '${op['name']}',
                            subtitle: [
                              if (DateTime.tryParse('${op['date']}')
                                  case final DateTime d)
                                _date(d),
                              if (op['account']?['name'] != null)
                                '${op['account']['name']}',
                              _apiPrice(op['amount']?.toString(),
                                  op['currency']?.toString() ?? c, hidden)
                            ].join(' · '))
                    ])
                  ]
                ])));
  }

  Widget _allocation(
      List<InvestmentAccount> wallets, AppLocalizations l, bool hidden) {
    final types = wallets.map((w) => w.account.accountType).toSet();
    final type = types.contains(_allocationType) ? _allocationType : null;
    final chosen = wallets
        .where((w) => type == null || w.account.accountType == type)
        .toList();
    final all = [for (final w in chosen) ...?w.positions];
    final reporting = all.map((h) => h.reportingCurrency).toSet();
    final converted = reporting.length == 1 &&
        reporting.single != null &&
        all.every(
            (h) => double.tryParse(h.reportingAmount ?? '')?.isFinite == true);
    final rows = <String,
        List<({String id, String name, String ticker, double value})>>{};
    final grouped = <(String, String),
        ({String id, String name, String ticker, double value})>{};
    final invalid = <String>{};
    final cashByCurrency = <String, double>{};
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
          final symbol = (h.ticker ?? '')
              .toUpperCase()
              .replaceFirst(RegExp('^CRYPTO:'), '');
          if (n == null || !n.isFinite || n < 0 || symbol.isEmpty) {
            invalid.add(c);
            continue;
          }
          final key =
              (c, _byWallet ? w.account.id : holdingKey(w.account.id, h));
          final old = grouped[key];
          grouped[key] = (
            id: key.$2,
            name: _byWallet ? w.account.name : h.securityName ?? symbol,
            ticker: symbol,
            value: (old?.value ?? 0) + n
          );
        }
      }
      for (final e in grouped.entries) {
        if (!invalid.contains(e.key.$1)) (rows[e.key.$1] ??= []).add(e.value);
      }
    }
    final compare = !_byWallet &&
        type == null &&
        rows.length == 1 &&
        invalid.isEmpty &&
        _targets.isNotEmpty &&
        rows.values.first.every((r) => r.value >= 0) &&
        rows.values.first.map((r) => r.ticker).toSet().length ==
            rows.values.first.length;
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context).textTheme;
    return ListView(padding: _scrollPadding(SureSpacing.xl), children: [
      if (types.length > 1) ...[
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
        if (_targetsKey != null)
          TextButton.icon(
              onPressed: _editTargets,
              icon: const Icon(Icons.tune, size: 18),
              label: Text(l.investmentsTargets)),
      ]),
      if (rows.isEmpty) Text(l.investmentsUnavailable),
      if (!_byWallet && type == null && _targets.isNotEmpty && !compare)
        Text(l.investmentsTargetsUnavailable),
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
          final key = (e.key, _byWallet, type);
          final index = hidden
              ? -1
              : items.indexWhere((r) => r.id == _selectedSlices[key]);
          void choose(int? i) {
            final id = i == null ? null : items[i].id;
            if (_selectedSlices[key] != id)
              setState(() => _selectedSlices[key] = id);
          }

          return Column(children: [
            CashFlowDonutChart(
                selectedIndex: index < 0 ? null : index,
                onSelected: choose,
                hidden: hidden,
                semanticLabel: '${l.investmentsAllocation} · ${e.key}',
                segments: [
                  for (var i = 0; i < items.length; i++)
                    DonutSegment(
                        value: items[i].value, color: colors[i % colors.length])
                ],
                center: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(index < 0 ? l.chartTotal : items[index].name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelMedium),
                  Text(
                      _money(index < 0 ? total : items[index].value, e.key,
                          hidden),
                      style: Theme.of(context).textTheme.titleMedium),
                  if (index >= 0)
                    Text(_ratio(items[index].value / total, hidden))
                ])),
            for (var i = 0; i < items.length; i++)
              ListTile(
                  selected: i == index,
                  onTap: hidden ? null : () => choose(i == index ? null : i),
                  leading: Icon(Icons.circle,
                      color: colors[i % colors.length], size: 14),
                  title: Text(items[i].name),
                  trailing: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(_money(items[i].value, e.key, hidden),
                          style: SureMoney.tabular(theme.titleSmall)),
                      Text(_ratio(items[i].value / total, hidden),
                          style: theme.bodySmall
                              ?.copyWith(color: palette.textSecondary)),
                    ],
                  ),
                  subtitle: compare
                      ? Text(_targetText(
                          l, items[i].ticker, items[i].value / total, hidden))
                      : null),
            if (compare)
              for (final t in _targets.keys
                  .where((s) => !items.any((i) => i.ticker == s)))
                ListTile(
                    title: Text(t),
                    subtitle: Text(_targetText(l, t, 0, hidden)),
                    trailing: Text(_ratio(0, hidden))),
          ]);
        }),
    ]);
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

  List<Widget> _performanceView(List<InvestmentAccount> wallets,
      AppLocalizations l, bool hidden, PortfolioReport report,
      {bool isLoading = false}) {
    final types = wallets.map((w) => w.account.accountType).toSet();
    final type = types.contains(_performanceType) ? _performanceType : null;
    final visible = wallets
        .where((w) => type == null || w.account.accountType == type)
        .toList();
    final scope =
        visible.where((w) => w.account.id == _performanceWallet).firstOrNull;
    final crypto = scope != null
        ? scope.account.accountType == 'crypto'
        : visible.isNotEmpty &&
            visible.every((w) => w.account.accountType == 'crypto');
    final investedOnly = crypto && !_includeCash;
    final histories = investedOnly ? report.cryptoInvested : report.wallets;
    final range = _range();
    return [
      if (types.length > 1) ...[
        SureSegmentedControl<String>(
            selected: type ?? 'all',
            segments: [
              SureSegment(value: 'all', label: l.commonAll),
              SureSegment(value: 'crypto', label: l.cryptoAccountType),
              SureSegment(value: 'investment', label: l.investmentType)
            ],
            onChanged: (v) => setState(() {
                  _performanceType = v == 'all' ? null : v;
                  _performanceWallet = null;
                })),
        const SizedBox(height: SureSpacing.xl),
      ],
      if (visible.length > 1) ...[
        Padding(
          padding: const EdgeInsets.only(top: SureSpacing.xs),
          child: SureSelectField<String?>(
            value: scope?.account.id ?? '',
            decoration: InputDecoration(
                labelText: l.portfolioSelector,
                prefixIcon: const Icon(Icons.account_balance_wallet_outlined)),
            items: [
              SureOption(value: '', label: l.performanceScope),
              for (final w in visible)
                SureOption(value: w.account.id, label: w.account.name)
            ],
            onChanged: (id) => setState(() => _performanceWallet = id),
          ),
        ),
        const SizedBox(height: SureSpacing.xl),
      ],
      if (crypto) ...[
        SwitchListTile.adaptive(
          title: Text(l.includeCash),
          contentPadding: const EdgeInsets.symmetric(horizontal: SureSpacing.xs),
          value: _includeCash,
          onChanged: _setIncludeCash,
        ),
        const SizedBox(height: SureSpacing.md),
      ],
      SureSegmentedControl<bool>(
          selected: _rateCurve,
          onChanged: (v) => setState(() => _rateCurve = v),
          segments: [
            SureSegment(value: false, label: l.performanceValue),
            SureSegment(value: true, label: l.chartReturn)
          ]),
      for (final c in (scope == null
          ? visible.map((w) => w.account.currency).toSet()
          : {scope.account.currency}))
        Builder(builder: (context) {
          final r = scope == null
              ? combineSeriesUnion([
                  for (final w in visible.where((w) => w.account.currency == c))
                    histories[(account: w.account.id, currency: c)] ??
                        <ReturnDay>[]
                ])
              : PeriodReturn(
                  histories[(account: scope.account.id, currency: c)] ?? []);
          if (r.days.isEmpty) {
            return ListTile(
                title: Text(c), subtitle: Text(l.coverageIncomplete));
          }
          String cash(int? n) =>
              _money(n == null ? null : n / minorScale(c), c, hidden);
          final years = r.days.map((d) => d.date.year).toSet();
          final first = r.days.first.date, last = r.days.last.date;
          int? cashAtClose;
          if (crypto && _includeCash && !_rateCurve) {
            final accounts = scope == null ? visible : [scope];
            final investedCloses = accounts
                .where((w) => w.account.currency == c)
                .map((w) => report
                    .cryptoInvested[(account: w.account.id, currency: c)]
                    ?.where((day) => day.date == last)
                    .firstOrNull
                    ?.close)
                .toList();
            if (investedCloses.isNotEmpty && !investedCloses.contains(null)) {
              cashAtClose = r.days.last.close -
                  investedCloses.cast<int>().reduce((a, b) => a + b);
            }
          }
          final expected = range.$2.difference(range.$1 ?? first).inDays + 1;
          final useEstimatedCurve = _rateCurve &&
              r.twr == null &&
              r.estimatedTwr != null &&
              r.verifiedDaysCount >= 2;
          final chartPoints =
              useEstimatedCurve ? r.estimatedPoints : r.points;
          final verified = r.points.where((p) => p.rate != null).lastOrNull;
          final uncheckedDay =
              r.points.where((p) => p.capital == null).firstOrNull?.day.date;
          final affected = <String>[];
          if (uncheckedDay != null) {
            for (final w in scope == null ? visible : [scope]) {
              final rows = histories[(account: w.account.id, currency: c)];
              if (rows != null &&
                  rows.any((d) => d.date == uncheckedDay && !d.verified)) {
                affected.add(w.account.name);
              }
            }
          }
          final theme = Theme.of(context).textTheme;
          return SureCard(
              margin: const EdgeInsets.only(top: SureSpacing.xl),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!hidden)
                      isLoading
                          ? const Padding(
                              padding: EdgeInsets.symmetric(vertical: 8),
                              child: SureSkeleton.box(
                                width: double.infinity,
                                height: 180,
                                borderRadius: 12,
                              ),
                            )
                          : PortfolioCurve(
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
                              valueLabel: investedOnly
                                  ? l.positionValue
                                  : l.portfolioTotalValue,
                              rate: _rateCurve,
                              currency: c,
                              scale: minorScale(c),
                              locale: _locale)
                    else
                      Text('••••', style: theme.headlineMedium),
                    if (useEstimatedCurve)
                      _observedDates(
                          r.days.first.date.subtract(const Duration(days: 1)),
                          r.days.last.date,
                          theme,
                          source: _estimatedLabel(l)),
                    if (cashAtClose != null)
                      Text(l.cashAtClose(_date(last), cash(cashAtClose)),
                          style: theme.bodySmall),
                    if (r.days.length < expected ||
                        r.twr == null ||
                        r.gain == null)
                      ExpansionTile(
                        key: ValueKey((
                          scope?.account.id,
                          type,
                          c,
                          _period,
                          _custom,
                          investedOnly
                        )),
                        tilePadding: EdgeInsets.zero,
                        childrenPadding: const EdgeInsets.only(bottom: 8),
                        expandedCrossAxisAlignment: CrossAxisAlignment.start,
                        expandedAlignment: Alignment.centerLeft,
                        title: Text(
                            r.days.length < expected
                                ? l.performanceCoverage(r.days.length, expected)
                                : l.performancePartial,
                            style: theme.labelMedium),
                        children: [
                          Text('${_date(first)} – ${_date(last)} · $c',
                              style: theme.bodySmall),
                          if (verified != null && verified.day.date != last)
                            Text(
                                l.performanceLastVerified(
                                    _date(verified.day.date)),
                                style: theme.bodySmall),
                          for (final name in affected)
                            Text(
                                l.performanceCheckAccount(
                                    name, _date(uncheckedDay!)),
                                style: theme.bodySmall),
                        ],
                      ),
                    if (r.gain != null) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(l.performanceInRange, style: theme.bodyMedium),
                          _returnWidget(r, c, hidden,
                              style: theme.titleSmall,
                              textAlign: TextAlign.start,
                              pill: true,
                              isLoading: isLoading,
                              skeletonWidth: 116),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text('${l.netContributions} · ${cash(r.deposits)}',
                          style: theme.bodySmall),
                    ] else if (r.hasEstimatedReturn) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text('${l.performanceInRange} (${_estimatedLabel(l)})',
                              style: theme.bodyMedium),
                          _returnWidget(r, c, hidden,
                              allowEstimated: true,
                              style: theme.titleSmall,
                              textAlign: TextAlign.start,
                              pill: true,
                              isLoading: isLoading,
                              skeletonWidth: 116),
                        ],
                      ),
                    ],
                    if (r.annualizedPersonalReturn != null)
                      ListTile(
                          title: Text(l.personalReturn),
                          trailing: SureReturnText(
                            percent: r.annualizedPersonalReturn,
                            percentText:
                                '${!hidden && r.annualizedPersonalReturn! > 0 ? "+" : ""}${_ratio(r.annualizedPersonalReturn, hidden)}',
                            hidden: hidden,
                            style: theme.titleSmall,
                          )),
                    if (_period == 4 || _period >= 1900 || _period == 2) ...[
                      Text(l.annualReturns,
                          style: Theme.of(context).textTheme.titleMedium),
                      for (final year in years.toList().reversed)
                        Builder(builder: (context) {
                          final y = PeriodReturn(r.days
                              .where((d) => d.date.year == year)
                              .toList());
                          return ListTile(
                              title: Text(
                                  '${_date(y.days.first.date)} – ${_date(y.days.last.date)}'),
                              subtitle: Text(
                                  '${l.netContributions}: ${cash(y.deposits)}'),
                              trailing: _returnWidget(y, c, hidden,
                                  allowEstimated: true,
                                  style: theme.titleSmall));
                        }),
                    ],
                  ]));
        }),
    ];
  }

  Widget _error(AppLocalizations l, Object? error, VoidCallback retry) {
    final unauthorized = error is InvestmentLoadException && error.unauthorized;
    return SureStatus(
        title: unauthorized ? l.investmentsSignIn : l.investmentsUnavailable,
        onRetry: retry);
  }

  String _masked(String value, bool hidden) =>
      hidden ? MoneyMasker.mask(value) : value;
}
