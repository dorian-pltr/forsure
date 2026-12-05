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
import '../services/api_config.dart';
import '../services/investments_service.dart';
import '../theme/sure_spacing.dart';
import '../utils/money_masker.dart';

import '../widgets/sure_card.dart';
import '../widgets/sure_segmented_control.dart';

enum _View { positions, allocation, performance }

class InvestmentsScreen extends StatefulWidget {
  const InvestmentsScreen({super.key, this.service, this.appBarActions});

  final InvestmentsService? service;
  final List<Widget>? appBarActions;

  @override
  State<InvestmentsScreen> createState() => _InvestmentsScreenState();
}

class _InvestmentsScreenState extends State<InvestmentsScreen> {
  late final _service = widget.service ?? InvestmentsService();
  late final _auth = context.read<AuthProvider>();
  late final _targetsKey = _auth.user == null
      ? null
      : 'investment_targets.${ApiConfig.baseUrl}.${_auth.user!.id}';
  late Future<List<InvestmentAccount>> _positions;
  Future<PortfolioReport>? _history;
  final _recentReports = <(DateTime?, DateTime), PortfolioReport>{};
  int _revision = 0;
  bool _byWallet = false, _crypto = false, _rateCurve = false;
  int _sort = 0;
  DateTimeRange? _custom;
  final _targets = <String, double>{};
  _View _view = _View.positions;
  int _period = 0;

  @override
  void initState() {
    super.initState();
    _positions = _loadPositions();
    _loadTargets();
  }

  @override
  void dispose() {
    if (widget.service == null) _service.close();
    super.dispose();
  }

  Future<String> _token() async {
    final token = await _auth.getValidAccessToken();
    if (token == null) {
      throw const InvestmentLoadException(unauthorized: true);
    }
    return token;
  }

  Future<List<InvestmentAccount>> _loadPositions() async {
    return _service.positions(await _token());
  }

  Future<void> _refresh() async {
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
    }
  }

  Future<void> _loadTargets() async {
    final key = _targetsKey;
    if (key == null) return;
    try {
      final preferences = await SharedPreferences.getInstance();
      if (mounted)
        setState(() => _byWallet = preferences.getBool('$key.wallet') ?? false);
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
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) return _error(l, snapshot.error, _refresh);
          final accounts = snapshot.data ?? [];
          if (accounts.isEmpty) {
            return Center(child: Text(l.investmentsNoAccounts));
          }
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(SureSpacing.xl),
                child: SureSegmentedControl<_View>(
                  selected: _view,
                  segments: [
                    SureSegment(
                        value: _View.positions, label: l.investmentsPositions),
                    SureSegment(
                        value: _View.allocation,
                        label: l.investmentsAllocation),
                    SureSegment(
                        value: _View.performance,
                        label: l.investmentsPerformance),
                  ],
                  onChanged: (view) => setState(() => _view = view),
                ),
              ),
              _controls(l),
              Expanded(
                  child: _view == _View.allocation
                      ? _allocation(accounts, l, hidden)
                      : FutureBuilder<PortfolioReport>(
                          future: _history ??= _loadHistory(accounts),
                          builder: (context, snap) {
                            final report =
                                snap.connectionState == ConnectionState.done
                                    ? snap.data
                                    : null;
                            final status = snap.hasError
                                ? _error(l, snap.error,
                                    () => setState(() => _history = null))
                                : snap.connectionState != ConnectionState.done
                                    ? const LinearProgressIndicator()
                                    : const SizedBox.shrink();
                            return RefreshIndicator(
                                onRefresh: _refresh,
                                child: ListView(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    padding:
                                        const EdgeInsets.all(SureSpacing.lg),
                                    children: [
                                      status,
                                      if (_view == _View.positions)
                                        ..._positionList(
                                            accounts, l, hidden, report)
                                      else if (report != null)
                                        ..._performanceView(
                                            accounts, l, hidden, report)
                                    ]));
                          })),
            ],
          );
        },
      ),
    );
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
      if (_recentReports.length >= 3)
        _recentReports.remove(_recentReports.keys.first);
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
  String _date(DateTime d) => DateFormat.yMMMd(_locale).format(d);
  String _gain(PeriodReturn? r, String c, bool hidden) {
    final gain = r?.gain;
    return '${_money(gain == null ? null : gain / minorScale(c), c, hidden)} · ${_ratio(r?.twr, hidden)}';
  }

  Widget _controls(AppLocalizations l) {
    final year = DateTime.now().year;
    return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Wrap(spacing: 16, alignment: WrapAlignment.center, children: [
          if (_view != _View.performance)
            DropdownButton<bool>(
                value: _byWallet,
                items: [
                  DropdownMenuItem(value: false, child: Text(l.bySecurity)),
                  DropdownMenuItem(value: true, child: Text(l.byWallet))
                ],
                onChanged: (v) {
                  if (v != null) _group(v);
                }),
          if (_view != _View.allocation)
            DropdownButton<int>(
                value: _period,
                items: [
                  for (final e in [
                    (0, l.oneMonth),
                    (1, l.threeMonths),
                    (2, l.investmentsYearToDate),
                    (3, l.oneYear),
                    (4, l.allTime),
                    (5, l.customDates)
                  ])
                    DropdownMenuItem(value: e.$1, child: Text(e.$2)),
                  for (var y = year - 1; y >= year - 5; y--)
                    DropdownMenuItem(value: y, child: Text('$y'))
                ],
                onChanged: _selectPeriod),
        ]));
  }

  List<Widget> _positionList(List<InvestmentAccount> wallets,
      AppLocalizations l, bool hidden, PortfolioReport? report) {
    final groups = groupPositions(wallets);
    final byCurrency = <String, List<MapEntry<PositionKey, PositionGroup>>>{};
    for (final e in groups.entries) {
      (byCurrency[e.key.currency] ??= []).add(e);
    }
    final assets = <Widget>[];
    if (_byWallet) {
      for (final w in wallets) {
        final c = w.account.currency,
            days = report?.wallets[(
              account: w.account.id,
              currency: w.account.currency
            )];
        assets.add(ExpansionTile(
            title: Text(w.account.name),
            subtitle: Text(
                '${_masked(w.account.balance, hidden)} · ${l.periodGain} ${_gain(days == null ? null : PeriodReturn(days), c, hidden)}'),
            children: [
              if (w.account.cashBalance != null)
                ListTile(
                    title: Text(l.brokerCash),
                    trailing: Text(_masked(w.account.cashBalance!, hidden))),
              if (w.positions == null)
                Text(l.investmentsUnavailable)
              else if (w.positions!.isEmpty)
                Text(l.investmentsNoPositions)
              else
                for (final e in groupPositions([w]).entries)
                  _positionTile(e, l, hidden, report, wallet: w),
            ]));
      }
    } else {
      assets.add(Align(
          alignment: AlignmentDirectional.centerStart,
          child: DropdownButton<int>(
              value: _sort,
              items: [
                for (final e in [
                  (0, l.sortValue),
                  (1, l.sortReturn),
                  (2, l.sortWeight)
                ])
                  DropdownMenuItem(value: e.$1, child: Text(e.$2))
              ],
              onChanged: (v) => setState(() => _sort = v ?? 0))));
      for (final e in byCurrency.entries) {
        final subtotal =
            PositionGroup.sumComplete(e.value.map((x) => x.value.value));
        final complete = wallets.every((w) => w.positions != null);
        assets.add(ListTile(
            title: Text('${l.positionValue} · ${e.key}'),
            trailing: Text(_money(complete ? subtotal : null, e.key, hidden))));
        final returns = {
          for (final p in e.value)
            p.key: combineSeries(report?.securities[p.key] ?? [])
        };
        double score(MapEntry<PositionKey, PositionGroup> p) => _sort == 1
            ? (returns[p.key]?.twr ?? double.negativeInfinity)
            : p.value.value ?? double.negativeInfinity;
        e.value.sort((a, b) => score(b).compareTo(score(a)));
        for (final p in e.value) {
          assets.add(_positionTile(p, l, hidden, report,
              performance: returns[p.key],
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
      {InvestmentAccount? wallet, PeriodReturn? performance, double? weight}) {
    final g = entry.value, c = g.currency;
    final walletData = wallet == null
        ? null
        : report?.positionWallets[(wallet.account.id, entry.key)];
    final r = wallet == null
        ? performance
        : (walletData == null ? null : PeriodReturn(walletData));
    final q = g.quantity, cost = g.cost, value = g.value;
    final ops = (report?.trades[entry.key] ?? [])
        .where(
            (op) => wallet == null || op['account']?['id'] == wallet.account.id)
        .toList()
      ..sort((a, b) => b['date'].compareTo(a['date']) as int);
    return ExpansionTile(
        key: PageStorageKey((wallet?.account.id, entry.key)),
        title: Text(g.name),
        subtitle: Text([
          '${l.periodGain} ${_gain(r, c, hidden)}',
          if (r != null && r.days.isNotEmpty)
            '${_date(r.days.first.date)} – ${_date(r.days.last.date)}',
          if (_sort == 2 && weight != null) _ratio(weight, hidden)
        ].join(' · ')),
        trailing: Text(_money(value, c, hidden)),
        children: [
          ListTile(
              title: Text(l.investmentsCost(_money(
                  q != null && q > 0 && cost != null ? cost / q : null,
                  c,
                  hidden))),
              subtitle: Text(
                  '${l.costBasis}: ${_money(cost, c, hidden)} · ${l.unrealized}: ${_money(cost != null && value != null ? value - cost : null, c, hidden)}')),
          for (final p in g.lots)
            ListTile(
                title: Text(p.wallet.account.name),
                subtitle: Text([
                  l.investmentsQuantity(_masked(p.holding.quantity, hidden)),
                  l.investmentsCost(
                      _masked(p.holding.averageCost ?? '—', hidden)),
                  '${l.lastPrice}: ${_masked(p.holding.price, hidden)}',
                  l.investmentsSnapshot(_date(p.holding.date)),
                  if (p.holding.priceDate != null)
                    '${l.quoteDate}: ${_date(p.holding.priceDate!)}'
                ].join(' · '))),
          if (ops.isNotEmpty) ListTile(title: Text(l.periodTrades)),
          for (final op in ops.take(8))
            ListTile(
                title: Text('${op['name']}'),
                subtitle:
                    Text('${op['date']} · ${op['account']?['name'] ?? ''}'),
                trailing: Text(_masked('${op['amount']}', hidden))),
        ]);
  }

  Widget _allocation(
      List<InvestmentAccount> wallets, AppLocalizations l, bool hidden) {
    final chosen = wallets
        .where((w) => !_crypto || w.account.accountType == 'crypto')
        .toList();
    final all = [for (final w in chosen) ...?w.positions];
    final reporting = all.map((h) => h.reportingCurrency).toSet();
    final converted = reporting.length == 1 &&
        reporting.single != null &&
        all.every(
            (h) => double.tryParse(h.reportingAmount ?? '')?.isFinite == true);
    final rows = <String, List<({String name, String ticker, double value})>>{};
    final grouped =
        <(String, String), ({String name, String ticker, double value})>{};
    final invalid = <String>{};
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
        !_crypto &&
        rows.length == 1 &&
        invalid.isEmpty &&
        _targets.isNotEmpty &&
        rows.values.first.every((r) => r.value >= 0) &&
        rows.values.first.map((r) => r.ticker).toSet().length ==
            rows.values.first.length;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Wrap(spacing: 12, children: [
        FilterChip(
            label: Text(l.cryptoOnly),
            selected: _crypto,
            onSelected: (v) => setState(() => _crypto = v)),
        if (_targetsKey != null)
          TextButton.icon(
              onPressed: _editTargets,
              icon: const Icon(Icons.tune),
              label: Text(l.investmentsTargets))
      ]),
      Text(l.investmentsWeightBasis),
      if (rows.isEmpty) Text(l.investmentsUnavailable),
      if (!_byWallet && !_crypto && _targets.isNotEmpty && !compare)
        Text(l.investmentsTargetsUnavailable),
      for (final e in rows.entries)
        Builder(builder: (context) {
          final items = e.value..sort((a, b) => b.value.compareTo(a.value));
          final total = items.fold(0.0, (n, r) => n + r.value);
          if (total <= 0) return const SizedBox.shrink();
          final colors = Colors.primaries;
          return Column(children: [
            CashFlowDonutChart(
                hidden: hidden,
                semanticLabel: '${l.investmentsAllocation} · ${e.key}',
                segments: [
                  for (var i = 0; i < items.length; i++)
                    DonutSegment(
                        value: items[i].value,
                        color: colors[(i * 3 + 5) % colors.length])
                ],
                center: Text(_money(total, e.key, hidden))),
            for (var i = 0; i < items.length; i++)
              ListTile(
                  leading: Icon(Icons.circle,
                      color: colors[(i * 3 + 5) % colors.length], size: 14),
                  title: Text(items[i].name),
                  trailing: Text(_ratio(items[i].value / total, hidden)),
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
      AppLocalizations l, bool hidden, PortfolioReport report) {
    return [
      SwitchListTile(
          title: Text(l.returnCurve),
          value: _rateCurve,
          onChanged: (v) => setState(() => _rateCurve = v)),
      for (final c in wallets.map((w) => w.account.currency).toSet())
        Builder(builder: (context) {
          final r = report.byCurrency(c);
          if (r.days.isEmpty)
            return ListTile(
                title: Text(c), subtitle: Text(l.coverageIncomplete));
          String cash(int? n) =>
              _money(n == null ? null : n / minorScale(c), c, hidden);
          final years = r.days.map((d) => d.date.year).toSet();
          final first = r.days.first.date, last = r.days.last.date;
          return SureCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text('$c · ${_date(first)} – ${_date(last)}'),
                ListTile(
                    title: Text(l.periodGain),
                    subtitle:
                        Text('${l.netContributions}: ${cash(r.deposits)}'),
                    trailing: Text(_gain(r, c, hidden))),
                if (!hidden)
                  PortfolioCurve(
                      points: r.points,
                      rate: _rateCurve,
                      currency: c,
                      scale: minorScale(c),
                      locale: _locale),
                if (r.gain == null) Text(l.coverageIncomplete),
                if (r.annualizedPersonalReturn != null)
                  ListTile(
                      title: Text(l.personalReturn),
                      trailing:
                          Text(_ratio(r.annualizedPersonalReturn, hidden))),
                if (_period == 4 || _period >= 1900 || _period == 2) ...[
                  Text(l.annualReturns,
                      style: Theme.of(context).textTheme.titleMedium),
                  for (final year in years.toList().reversed)
                    Builder(builder: (context) {
                      final y = PeriodReturn(
                          r.days.where((d) => d.date.year == year).toList());
                      return ListTile(
                          title: Text(
                              '${_date(y.days.first.date)} – ${_date(y.days.last.date)}'),
                          subtitle: Text(
                              '${l.netContributions}: ${cash(y.deposits)}'),
                          trailing: Text(_gain(y, c, hidden)));
                    }),
                ],
              ]));
        })
    ];
  }

  Widget _error(AppLocalizations l, Object? error, VoidCallback retry) {
    final unauthorized = error is InvestmentLoadException && error.unauthorized;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(unauthorized ? l.investmentsSignIn : l.investmentsUnavailable),
          TextButton(onPressed: retry, child: Text(l.commonTryAgain)),
        ],
      ),
    );
  }

  String _masked(String value, bool hidden) =>
      hidden ? MoneyMasker.mask(value) : value;
}
