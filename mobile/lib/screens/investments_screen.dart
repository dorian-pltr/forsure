import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import '../models/account_holding.dart';
import '../providers/auth_provider.dart';
import '../providers/privacy_provider.dart';
import '../services/api_config.dart';
import '../services/investments_service.dart';
import '../theme/sure_spacing.dart';
import '../utils/money_masker.dart';
import '../widgets/money_text.dart';
import '../widgets/sure_card.dart';
import '../widgets/sure_segmented_control.dart';

enum _View { positions, allocation, performance }

class InvestmentsScreen extends StatefulWidget {
  const InvestmentsScreen({super.key, this.service});

  final InvestmentsService? service;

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
  final _performances = <int, Future<List<InvestmentReturn>>>{};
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
      _positions = next;
      _performances.clear();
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

  Future<List<InvestmentReturn>> _performance(
    List<InvestmentAccount> accounts,
    int period,
  ) async {
    final today = DateTime.now();
    final (start, end) = switch (period) {
      0 => (DateTime(today.year, today.month), today),
      -1 => (DateTime(today.year), today),
      _ => (DateTime(period), DateTime(period, 12, 31)),
    };
    return _service.performance(
      accounts: accounts,
      token: await _token(),
      start: start,
      end: end,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final hidden = context.watch<PrivacyProvider>().hidden;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.investmentsTitle),
        actions: [
          IconButton(
            tooltip:
                hidden ? l.navShowAmounts : l.settingsPrivacyHideAmountsLabel,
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
          if (accounts.isEmpty)
            return Center(child: Text(l.investmentsNoAccounts));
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
              Expanded(
                child: switch (_view) {
                  _View.positions => _positionList(accounts, l, hidden),
                  _View.allocation => _allocation(accounts, l, hidden),
                  _View.performance => _performanceView(accounts, l, hidden),
                },
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _positionList(
    List<InvestmentAccount> accounts,
    AppLocalizations l,
    bool hidden,
  ) {
    final dateFormat =
        DateFormat.yMMMd(Localizations.localeOf(context).toString());
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
            SureSpacing.xl, 0, SureSpacing.xl, SureSpacing.xl),
        children: [
          for (final account in accounts)
            SureCard(
              margin: const EdgeInsets.only(bottom: SureSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(account.account.name,
                      style: Theme.of(context).textTheme.titleMedium),
                  Text(_masked(account.account.balance, hidden)),
                  if (account.positions == null)
                    Text(l.investmentsUnavailable)
                  else if (account.positions!.isEmpty)
                    Text(l.investmentsNoPositions)
                  else ...[
                    Text(l.investmentsSnapshot(
                        dateFormat.format(account.positions!.first.date))),
                    for (final holding in account.positions!)
                      _holding(holding, l, hidden),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _holding(AccountHolding holding, AppLocalizations l, bool hidden) {
    final name = holding.securityName ??
        holding.ticker ??
        l.accountDetailHoldingFallback;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(name),
      subtitle: Text([
        if (holding.ticker != null && holding.ticker != name) holding.ticker!,
        l.investmentsQuantity(_masked(holding.quantity, hidden)),
        l.investmentsCost(holding.averageCost == null
            ? '—'
            : _masked(holding.averageCost!, hidden)),
      ].join(' · ')),
      trailing: Text(
        _masked(holding.amount, hidden),
        style: SureMoney.tabular(Theme.of(context).textTheme.bodyMedium),
      ),
    );
  }

  Widget _allocation(
    List<InvestmentAccount> accounts,
    AppLocalizations l,
    bool hidden,
  ) {
    final weights = InvestmentsService.weights(accounts);
    final currencies = weights.map((weight) => weight.currency).toSet();
    final uniqueTickers = weights.map((weight) => weight.ticker).toSet();
    final possibleComparison = currencies.length == 1 &&
        uniqueTickers.length == weights.length &&
        accounts.every((account) =>
            account.positions?.every(
              (position) => position.currency == currencies.single,
            ) ??
            false);
    final format = NumberFormat.decimalPatternDigits(
      locale: Localizations.localeOf(context).toString(),
      decimalDigits: 1,
    );
    String percent(double number) =>
        hidden ? '•••' : '${format.format(number)}%';
    final rows = [
      for (final weight in weights)
        (
          weight.ticker,
          weight.name,
          weight.currency,
          weight.percent,
          possibleComparison && _targets.isNotEmpty
              ? _targets[weight.ticker] ?? 0
              : null,
        ),
      if (possibleComparison)
        for (final target in _targets.entries)
          if (target.value > 0 &&
              !weights.any((weight) => weight.ticker == target.key))
            (target.key, null, currencies.single, 0.0, target.value),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(
          SureSpacing.xl, 0, SureSpacing.xl, SureSpacing.xl),
      children: [
        if (_targetsKey != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: _editTargets,
              icon: const Icon(Icons.tune),
              label: Text(l.investmentsTargets),
            ),
          ),
        if (_targets.isNotEmpty && !possibleComparison)
          Text(l.investmentsTargetsUnavailable),
        if (rows.isEmpty)
          Text(l.investmentsUnavailable)
        else
          SureCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.investmentsWeightBasis,
                    style: Theme.of(context).textTheme.titleSmall),
                for (final (ticker, name, currency, actual, target) in rows)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      name != null && name != ticker
                          ? '$name · $ticker · $currency'
                          : '$ticker · $currency',
                    ),
                    subtitle: target == null
                        ? null
                        : Text(l.investmentsTargetComparison(
                            percent(target),
                            hidden
                                ? '•••'
                                : '${format.format(actual - target)} pp',
                          )),
                    trailing: Text(percent(actual)),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _performanceView(
    List<InvestmentAccount> accounts,
    AppLocalizations l,
    bool hidden,
  ) {
    final year = DateTime.now().year;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
          SureSpacing.xl, 0, SureSpacing.xl, SureSpacing.xl),
      children: [
        DropdownButton<int>(
          value: _period,
          isExpanded: true,
          items: [
            DropdownMenuItem(value: 0, child: Text(l.investmentsThisMonth)),
            DropdownMenuItem(value: -1, child: Text(l.investmentsYearToDate)),
            for (var y = year - 1; y >= year - 5; y--)
              DropdownMenuItem(value: y, child: Text(y.toString())),
          ],
          onChanged: (period) {
            if (period != null) setState(() => _period = period);
          },
        ),
        FutureBuilder<List<InvestmentReturn>>(
          future: _performances.putIfAbsent(
              _period, () => _performance(accounts, _period)),
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return _error(l, snapshot.error,
                  () => setState(() => _performances.remove(_period)));
            }
            final values = snapshot.data ?? [];
            if (values.isEmpty) return Text(l.investmentsUnavailable);
            final locale = Localizations.localeOf(context).toString();
            return SureCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.investmentsMarketChange),
                  for (final result in values)
                    _returnRow(result, locale, hidden),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _returnRow(InvestmentReturn result, String locale, bool hidden) {
    final currency =
        NumberFormat.simpleCurrency(name: result.currency, locale: locale);
    var divisor = 1;
    for (var i = 0; i < currency.decimalDigits!; i++) {
      divisor *= 10;
    }
    final amount = result.marketChange / divisor;
    final percent = result.percent;
    final ratio =
        NumberFormat.decimalPatternDigits(locale: locale, decimalDigits: 1);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(result.currency),
      subtitle: percent == null
          ? null
          : Text(hidden ? '•••' : '${ratio.format(percent)}%'),
      trailing: MoneyText(
        _masked(currency.format(amount), hidden),
        trend: hidden ? MoneyTrend.neutral : SureMoney.trendForAmount(amount),
      ),
    );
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
