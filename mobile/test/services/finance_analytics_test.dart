import 'package:flutter_test/flutter_test.dart';
import 'package:sure_mobile/models/wealth_projection.dart';
import 'package:sure_mobile/services/rebalancing_engine.dart';
import 'package:sure_mobile/services/wealth_projection_engine.dart';

import '../../tool/finance_analytics.dart';

void main() {
  test('Smart DCA keeps every cent and agrees with the mobile planner',
      () async {
    const current = {'ETF': 90000, 'OFF_TARGET': 13000, 'BTC': 10000};
    const targets = {'ETF': 40.0, 'BTC': 30.0, 'SOL': 30.0};
    final result = await calculate('smart-dca', {
      'contract_version': 1,
      'contribution_cents': 90001,
      'holdings_cents': current,
      'targets_percent': targets,
    });
    final mobile = RebalancingEngine.compute(
      currentValues: current.map((key, value) => MapEntry(key, value / 100)),
      targetsPercent: targets,
      contribution: 900.01,
      minorUnitScale: 100,
    );
    final buys = result['buy_provisions_cents'] as Map<String, int>;
    expect(buys, {
      for (final item in mobile.items)
        item.ticker: (item.tradeAmount * 100).round(),
    });
    expect(buys.values.reduce((a, b) => a + b), 90001);
    expect(buys.values, everyElement(greaterThanOrEqualTo(0)));
    expect(buys['OFF_TARGET'], 0);
  });

  test('salary funding honors envelope balances and rounds exactly', () async {
    final result = await calculate('funding', {
      'contract_version': 1,
      'contribution_cents': 90001,
      'holdings_cents': {'ETF': 100000, 'BTC': 20000, 'SOL': 20000},
      'targets_percent': {'ETF': 60, 'BTC': 20, 'SOL': 20},
      'groups': {
        'pea': ['ETF'],
        'crypto': ['BTC', 'SOL']
      },
      'balances_cents': {'pea': 250000, 'crypto': 40000},
    });
    expect(result['envelopes_cents'], {'pea': 0, 'crypto': 90001});
    expect(
        result['buy_provisions_cents'], {'ETF': 0, 'BTC': 45001, 'SOL': 45000});
  });

  test('FIRE delays December and January in both projection modes', () async {
    const input = ProjectionInputs(
      id: 'later',
      startingCapital: 10000,
      monthlyContribution: 900,
      horizonYears: 1,
      expectedAnnualReturn: 0,
      annualInflation: 0,
      annualVolatility: 0,
    );
    final result = await calculate('fire', {
      'contract_version': 1,
      'reference_month': '2026-12-01',
      'first_contribution_months': {'later': '2027-02-01'},
      'scenarios': [input.toJson()],
    });
    final report = (result['scenarios'] as List).single as Map;
    expect(report['contribution_delay_months'], 2);
    expect(report['first_year_contributions_eur'], 9000);
    expect(report['projected_value_eur'], 19000);
    final mobile = WealthProjectionEngine.runMonteCarlo(
      input,
      contributionDelayMonths: 2,
      startYear: 2026,
    );
    expect(report['monte_carlo']['p50_eur'], mobile.p50Series.last);
    expect(report['monte_carlo']['simulations'], 1000);
  });

  test('fee evidence excludes principal, supermarket and split parents',
      () async {
    Map<String, Object> debit(String category, int cents) => {
          'currency': 'EUR',
          'signed_amount_cents': -cents,
          'category': {'name': category},
          'account': {'name': 'Wallet'},
        };
    final result = await calculate('fees', {
      'contract_version': 1,
      'accounts': [
        {'id': 'wallet', 'name': 'Wallet', 'balance': 20000}
      ],
      'holdings': [
        {'ticker': 'DCAM.PA', 'name': 'ETF', 'amount': 10000},
        {'ticker': 'LQQ.PA', 'name': 'ETF', 'amount': 10000},
      ],
      'trades': [
        {
          'currency': 'EUR',
          'account': {'name': 'Wallet'},
          'security': {'ticker': 'DCAM.PA'},
          'fee_decimal': '4.00',
          'amount': '€1000.00',
        },
      ],
      'transactions': [
        debit('Frais bancaires', 500),
        {...debit('Courses', 4999), 'name': 'Grand Frais'},
        {...debit('Apport Crypto', 50000), 'notes': 'Frais de carte'},
        {...debit('Frais', 17795), 'kind': 'funds_movement'},
        {...debit('Frais', 3200), 'split_parent': true},
        {...debit('Frais', 3000), 'investment_activity_label': 'Withdrawal'},
      ],
      'fee_config': {
        'securityTerOverrides': {'DCAM': 0.0025}
      },
      'drag': {
        'monthly_contribution': 500,
        'gross_return': 0.075,
        'target_rate': 0.002,
        'horizon_years': 30,
      },
    });
    expect(result['paid_fees']['total_eur'], 9);
    expect(
        result['ongoing_fees']['weighted_ter_rate'], closeTo(0.00425, 1e-10));
    expect(result['ongoing_fees']['estimated_annual_cost_eur'], 85);
  });

  test('performance exposes covered dates when the start is missing', () async {
    Map<String, Object> balance(String date, int open, int close) => {
          'date': date,
          'currency': 'EUR',
          'start_balance_cents': open,
          'end_balance_cents': close,
          'net_market_flows_cents': close - open,
        };
    final result = await calculate('performance', {
      'contract_version': 1,
      'start': '2026-09-11',
      'end': '2026-12-10',
      'include_cash': true,
      'accounts': [
        {
          'id': 'wallet',
          'name': 'Wallet',
          'currency': 'EUR',
          'balance': '108.00',
          'account_type': 'crypto'
        },
      ],
      'wallets': {
        'wallet': {
          'balances': [
            balance('2026-12-09', 10000, 10400),
            balance('2026-12-10', 10400, 10800),
          ],
          'transactions': [],
          'trades': [],
          'holdings': [],
        },
      },
      'transfers': [],
    });
    final row = (result['currencies'] as List).single;
    expect(row['status'], 'partial');
    expect(row['covered_from'], '2026-12-09');
    expect(row['covered_through'], '2026-12-10');
    expect(row['time_weighted_return'], closeTo(0.08, 1e-10));
  });

  test('the CLI and app carry zero with and without cash and retain the actual date', () async {
    Map<String, dynamic> wallet(int open, int close) => {
      'balances': [{
        'date': '2026-12-12', 'currency': 'EUR',
        'start_balance_cents': open, 'end_balance_cents': close,
        'start_cash_balance_cents': 0, 'end_cash_balance_cents': 0,
        'start_non_cash_balance_cents': open, 'end_non_cash_balance_cents': close,
        'net_market_flows_cents': close-open,
      }],
      'transactions': [], 'trades': [], 'holdings': [],
    };
    final active = wallet(10000, 11000);
    active['balances'].add(<String,Object>{...active['balances'].first as Map<String,Object>,
      'date':'2026-12-13','start_balance_cents':11000,'start_non_cash_balance_cents':11000,
      'net_market_flows_cents':0});
    active['holdings'] = [
      for (final d in [11,12,13]) {
        'id':'$d','security':{'id':'abc','ticker':'ABC'},'date':'2026-12-$d',
        'currency':'EUR','qty':'1','price':d==11?'100':'110','amount':d==11?'100':'110',
      },
    ];
    for (final cash in [true,false]) {
      final result = await calculate('performance', {
        'contract_version':1,'include_cash':cash,'start':'2026-12-12','end':'2026-12-13',
        'accounts':[for (final id in ['active','closed']) {
          'id':id,'name':id,'balance':id=='closed'?'0':'110',
          'account_type':id=='closed'?'crypto':'investment','currency':'EUR',
        }],
        'wallets':{'active':active,'closed':wallet(0,0)},'transfers':[],
      });
      final row = (result['currencies'] as List).single;
      expect(row['status'], 'full');
      expect(row['value_cents'],11000);
      expect(row['time_weighted_return'],closeTo(.1,1e-10));
      expect(row['covered_through'],'2026-12-13');
      expect(row['zero_carry_days'],1);
      expect(row['zero_carries'].single['last_statement'],'2026-12-12');
    }
  });

  test('rejects different contracts without falling back', () async {
    await expectLater(
        calculate('smart-dca', {'contract_version': 2}), throwsFormatException);
  });
}
