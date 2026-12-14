import 'dart:convert';
import 'dart:io';

import 'package:sure_mobile/models/account.dart';
import 'package:sure_mobile/models/fee_analysis.dart';
import 'package:sure_mobile/models/investment_account.dart';
import 'package:sure_mobile/models/portfolio_history.dart';
import 'package:sure_mobile/models/wealth_projection.dart';
import 'package:sure_mobile/services/fee_analysis_engine.dart';
import 'package:sure_mobile/services/portfolio_report.dart';
import 'package:sure_mobile/services/rebalancing_engine.dart';
import 'package:sure_mobile/services/wealth_projection_engine.dart';

const engineRevision =
    String.fromEnvironment('FORSURE_REVISION', defaultValue: 'development');
const contractVersion = 1;

Future<void> main(List<String> args) async {
  try {
    final command = args.single;
    final result = command == 'version'
        ? const <String, Object?>{}
        : await calculate(command,
            jsonDecode(await stdin.transform(utf8.decoder).join()) as JsonRow);
    stdout.writeln(jsonEncode({
      'contract_version': contractVersion,
      'engine_revision': engineRevision,
      ...result,
    }));
  } on Object {
    stderr.writeln('ForSure analytics rejected the request.');
    exitCode = 2;
  }
}

Future<JsonRow> calculate(String command, JsonRow data) async {
  if (data['contract_version'] != contractVersion) {
    throw const FormatException('Unsupported contract version');
  }
  return switch (command) {
    'smart-dca' => _smartDca(data),
    'funding' => _funding(data),
    'fire' => _fire(data),
    'fees' => _fees(data),
    'performance' => await _performance(data),
    _ => throw const FormatException('Unknown command'),
  };
}

double _number(Object? raw) {
  final parsed = double.tryParse('$raw');
  if (parsed == null || !parsed.isFinite) {
    throw const FormatException('Expected a finite number');
  }
  return parsed;
}

List<JsonRow> _rows(Object? raw) => (raw as List).cast<JsonRow>();
Map<String, double> _doubles(Object? raw) =>
    (raw as JsonRow).map((key, value) => MapEntry(key, _number(value)));
Map<String, int> _ints(Object? raw) => (raw as JsonRow).cast<String, int>();

JsonRow _smartDca(JsonRow data) {
  final cents = data['contribution_cents'] as int;
  final current = data['holdings_amounts'] == null
      ? _ints(data['holdings_cents'])
          .map((key, value) => MapEntry(key, value / 100))
      : _doubles(data['holdings_amounts']);
  final targets = _doubles(data['targets_percent']);
  if (cents < 0 ||
      current.values.any((value) => value < 0) ||
      targets.values.any((value) => value < 0) ||
      (targets.values.fold(0.0, (a, b) => a + b) - 100).abs() > 0.0001) {
    throw const FormatException('Invalid holdings, contribution or targets');
  }
  final plan = RebalancingEngine.compute(
    currentValues: current,
    targetsPercent: targets,
    contribution: cents / 100,
    minorUnitScale: 100,
  );
  return {
    'investment_total_cents': cents,
    'portfolio_value_cents':
        (100 * current.values.fold(0.0, (a, b) => a + b)).round(),
    'buy_provisions_cents': {
      for (final item in plan.items)
        item.ticker: (item.tradeAmount * 100).round(),
    },
    'positions': [
      for (final item in plan.items)
        {
          'ticker': item.ticker,
          'current_cents': (item.currentValue * 100).round(),
          'target_percent': item.targetPercent,
          'current_percent': item.currentWeight * 100,
          'after_percent': item.postWeight * 100,
        },
    ],
  };
}

JsonRow _funding(JsonRow data) {
  final result = RebalancingEngine.allocateEnvelopes(
    holdings: _ints(data['holdings_cents']),
    targets: _doubles(data['targets_percent']),
    groups: (data['groups'] as JsonRow)
        .map((key, value) => MapEntry(key, (value as List).cast<String>())),
    balances: _ints(data['balances_cents']),
    contribution: data['contribution_cents'] as int,
  );
  return {
    'envelopes_cents': result.envelopes,
    'buy_provisions_cents': result.buys
  };
}

JsonRow _fire(JsonRow data) {
  final reference = DateTime.parse(data['reference_month'] as String);
  final starts =
      (data['first_contribution_months'] ?? <String, dynamic>{}) as JsonRow;
  return {
    'reference_month': isoDay(reference).substring(0, 7),
    'scenarios': [
      for (final row in _rows(data['scenarios']))
        _project(ProjectionInputs.fromJson(row)!, reference, starts),
    ],
  };
}

JsonRow _project(ProjectionInputs input, DateTime reference, JsonRow starts) {
  final first = (starts[input.id] as String?) ??
      input.firstContributionMonth?.toIso8601String();
  final delay = first == null
      ? 0
      : WealthProjectionEngine.monthsUntilContribution(
          reference, DateTime.parse(first));
  final result = WealthProjectionEngine.project(
    input,
    startYear: reference.year,
    contributionDelayMonths: delay,
  );
  final simulation = WealthProjectionEngine.runMonteCarlo(
    input,
    startYear: reference.year,
    contributionDelayMonths: delay,
  );
  return {
    'id': input.id,
    'name': input.name,
    'horizon_years': input.horizonYears,
    'adjust_for_inflation': input.adjustForInflation,
    'first_contribution_month': first?.substring(0, 7),
    'contribution_delay_months': delay,
    'years_to_fire': result.yearsToFire,
    'projected_value_eur': result.finalValue,
    'projected_after_tax_eur': result.finalAfterTaxValue,
    'fire_target_eur': result.fireTarget,
    for (final milestone in result.milestones)
      if (milestone.kind != FireMilestoneKind.fire)
        switch (milestone.kind) {
          FireMilestoneKind.coastFire => 'coast_fire_target_eur',
          FireMilestoneKind.leanFire => 'lean_fire_target_eur',
          FireMilestoneKind.fatFire => 'fat_fire_target_eur',
          FireMilestoneKind.fire => 'fire_target_eur',
        }: milestone.targetAmount,
    'first_year_contributions_eur': result.points[1].annualContribution,
    'monte_carlo': {
      'simulations': simulation.simulations,
      'fire_probability': simulation.fireSuccessProbability,
      'p10_eur': simulation.p10Series.last,
      'p50_eur': simulation.p50Series.last,
      'p90_eur': simulation.p90Series.last,
    },
  };
}

JsonRow _fees(JsonRow data) {
  final paid = FeeAnalysisEngine.paidFromBook(
    currency: 'EUR',
    trades: _rows(data['trades']),
    transactions: _rows(data['transactions']),
  );
  final ongoing = FeeAnalysisEngine.analyzeOngoing(
    currency: 'EUR',
    holdings: [
      for (final holding in _rows(data['holdings']))
        (
          ticker: holding['ticker'] as String,
          name: holding['name'] as String,
          value: _number(holding['amount']),
        ),
    ],
    accounts: [
      for (final account in _rows(data['accounts']))
        (
          accountId: account['id'] as String,
          accountName: account['name'] as String,
          value: _number(account['balance']),
        ),
    ],
    config: FeeRateConfig.fromJson(data['fee_config']),
  );
  final options = data['drag'] as JsonRow;
  final monthly = _number(options['monthly_contribution']);
  final gross = _number(options['gross_return']);
  final target = _number(options['target_rate']);
  final current = options['current_rate'] == null
      ? ongoing.dragCurrentRate
      : _number(options['current_rate']);
  final drag = FeeAnalysisEngine.simulateFeeDrag(
    startingCapital: ongoing.dragStartingCapital,
    monthlyContribution: monthly,
    grossAnnualReturn: gross,
    currentFeeRate: current,
    targetFeeRate: target,
    horizonYears: options['horizon_years'] as int,
    fireTarget: (options['fire_target'] as num?)?.toDouble(),
  );
  return {
    'paid_fees': {
      'total_eur': paid.totalFees,
      'trading_eur': paid.tradingFees,
      'account_bank_eur': paid.accountFees,
      'traded_volume_eur': paid.tradedVolume,
      'fee_to_volume_ratio': paid.feeToVolumeRatio,
      'by_account': {for (final row in paid.byAccount) row.label: row.amount},
      'by_security': {for (final row in paid.bySecurity) row.label: row.amount},
    },
    'ongoing_fees': {
      'invested_value_eur': ongoing.totalInvestedValue,
      'estimated_annual_cost_eur': ongoing.totalAnnualCost,
      'weighted_ter_rate': ongoing.weightedTerRate,
      'weighted_wrapper_rate': ongoing.weightedWrapperRate,
      'total_weighted_rate': ongoing.totalWeightedRate,
      'high_fee_count': ongoing.holdings.where((row) => row.isHighFee).length +
          ongoing.accounts.where((row) => row.isHighFee).length,
      'holdings': [
        for (final row in ongoing.holdings)
          {
            'ticker': row.ticker,
            'value_eur': row.value,
            'ter_rate': row.ter,
            'annual_cost_eur': row.annualCost,
            'source': row.isCustom
                ? 'custom'
                : row.isKnownDefault
                    ? 'auto'
                    : 'unset',
          },
      ],
      'accounts': [
        for (final row in ongoing.accounts)
          {
            'account_id': row.accountId,
            'account_name': row.accountName,
            'value_eur': row.value,
            'wrapper_rate': row.wrapperRate,
            'annual_cost_eur': row.annualCost,
          },
      ],
    },
    'fee_drag': {
      'starting_capital_eur': ongoing.dragStartingCapital,
      'monthly_contribution': monthly,
      'gross_return': gross,
      'current_rate': current,
      'target_rate': target,
      'horizon_years': drag.points.last.yearOffset,
      'loss_at_horizon_eur': drag.points.last.cumulativeLoss,
      'loss_10y_eur': drag.lossAt10Years,
      'loss_20y_eur':
          drag.points.last.yearOffset >= 20 ? drag.lossAt20Years : null,
      'loss_30y_eur':
          drag.points.last.yearOffset >= 30 ? drag.lossAt30Years : null,
      'extra_fire_months': drag.extraFireMonths,
    },
  };
}

class _SnapshotReader implements PortfolioDataReader {
  const _SnapshotReader(this.wallets, this.transfers);
  final Map<String, JsonRow> wallets;
  final List<JsonRow> transfers;

  @override
  Future<List<JsonRow>> list(String path, Map<String, String> filters) async =>
      path == 'transfers'
          ? transfers
          : _rows(wallets[filters['account_id']]![path]);
}

Future<JsonRow> _performance(JsonRow data) async {
  final accounts = _rows(data['accounts']).map(Account.fromJson).toList();
  final start = dayOf(DateTime.parse(data['start'] as String));
  final end = dayOf(DateTime.parse(data['end'] as String));
  final includeCash = data['include_cash'] as bool;
  final report = await PortfolioReport.load(
    _SnapshotReader(
      (data['wallets'] as JsonRow).cast<String, JsonRow>(),
      _rows(data['transfers']),
    ),
    accounts.map((a) => InvestmentAccount(a, null)).toList(),
    start,
    end,
  );
  final rows = includeCash ? report.wallets : report.cryptoInvested;
  return {
    'requested_from': isoDay(start),
    'requested_through': isoDay(end),
    'include_cash': includeCash,
    'currencies': [
      for (final currency in accounts.map((a) => a.currency).toSet())
        _performanceSummary(currency, accounts, rows, start, end, includeCash),
    ],
  };
}

JsonRow _performanceSummary(
    String currency,
    List<Account> accounts,
    Map<WalletKey, List<ReturnDay>> rows,
    DateTime start,
    DateTime end,
    bool includeCash) {
  final scoped = accounts.where((a) => a.currency == currency).toList();
  final series = [
    for (final a in scoped)
      rows[(account: a.id, currency: currency)] ?? <ReturnDay>[],
  ];
  final window =
      portfolioReturnWindow(series, start, end, investedOnly: !includeCash);
  final full = window.full;
  final exact = full.availableReturn;
  final estimate = window.estimate;
  final estimated = window.useEstimate;
  final lastDay = full.days.lastOrNull?.date;
  final coverage =
      partialPortfolioValueDates(full.days.map((d) => d.date), series)[lastDay];
  String? date(ReturnDay? day) => day == null ? null : isoDay(day.date);
  return {
    'currency': currency,
    'status': window.complete
        ? 'full'
        : estimated
            ? 'estimated'
            : exact.hasReturn
                ? 'partial'
                : 'unavailable',
    'value_cents': full.days.lastOrNull?.close,
    'value_as_of': date(full.days.lastOrNull),
    'value_oldest_carried_close': switch (coverage?.oldestCarriedClose) {
      final DateTime day => isoDay(day),
      null => null,
    },
    'value_has_missing_account': coverage?.missingAccount ?? false,
    'available_from': date(full.days.firstOrNull),
    'covered_from': date(exact.days.firstOrNull),
    'covered_through': date(exact.days.lastOrNull),
    'gain_cents': exact.gain,
    'net_deposits_cents': exact.deposits,
    'time_weighted_return': exact.twr,
    'annualized_personal_return': exact.annualizedPersonalReturn,
    'estimated_return': estimated ? estimate.last.rate : null,
    'estimated_from': estimated ? date(estimate.first.day) : null,
    'estimated_through': estimated ? date(estimate.last.day) : null,
    'days_available': full.days.length,
    'days_requested': end.difference(start).inDays + 1,
    'zero_carry_days': series.expand((days) => days)
        .where((d) => d.zeroFrom != null).map((d) => d.date).toSet().length,
    'zero_carries': [
      for (var i = 0; i < scoped.length; i++)
        for (final entry in zeroReports(series[i]).entries)
          {
            'account': scoped[i].name,
            'last_statement': isoDay(entry.key),
            'from': isoDay(entry.value.first),
            'through': isoDay(entry.value.last),
          },
    ],
    'missing_accounts': [
      for (var i = 0; i < scoped.length; i++)
        if (series[i].isEmpty) scoped[i].name,
    ],
  };
}
