import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sure_mobile/models/account.dart';
import 'package:sure_mobile/models/portfolio_history.dart';
import 'package:sure_mobile/services/investments_service.dart';
import 'package:sure_mobile/services/portfolio_report.dart';
import 'package:sure_mobile/services/portfolio_reader.dart';
import 'package:sure_mobile/services/api_config.dart';

void main() {
  final date = DateTime.utc(2026, 1, 1);
  test('an observed zero is complete but cannot prove the next balance', () {
    final next = date.add(const Duration(days: 1));
    final coverage = partialPortfolioValueDates([date, next], [
      [ReturnDay(date, 100, 100), ReturnDay(next, 100, 100)],
      [ReturnDay(date, 0, 0)],
    ]);
    expect(coverage.keys, [next]);
    expect(coverage[next], (missingAccount: true, oldestCarriedClose: null));
  });

  test('only an empty reconciled wallet can bridge missing statements', () async {
    final second = DateTime.utc(2026, 1, 2);
    final third = DateTime.utc(2026, 1, 3);
    const key = (account: 'test', currency: 'EUR');
    Future<PortfolioReport> load({String type = 'crypto', String balance = '0',
        JsonRow? patch, String? activity, DateTime? start, bool duplicate = false}) {
      final anchor = {..._balance(1, 0, 0), 'end_cash_balance_cents': 0, ...?patch};
      return PortfolioReport.load(_BookReader((path, filters) {
        if (path == 'balances') {
          expect(filters['start_date'], isoDay(date));
          return [anchor, if (duplicate) anchor];
        }
        if (path == activity) {
          if (path == 'holdings') return [_holding(2, 0, qty: '0.00000001')];
          return [{'date': isoDay(second), 'currency':'EUR', 'qty':'1'}];
        }
        return [];
      }), [InvestmentAccount(Account(id: 'test', name: 'Wallet', balance: balance,
          currency: 'EUR', accountType: type, balanceDate: date), [])],
          start ?? date, third);
    }
    for (final type in ['crypto', 'investment']) {
      final report = await load(type: type);
      for (final rows in [report.wallets, report.cryptoInvested]) {
        final series = rows[key]!;
        expect(series.map((day) => day.date), [date, second, third]);
        expect(zeroReports(series), {date: [second, third]});
        expect(PeriodReturn(series).twr, isNull);
        final live = [
          ReturnDay(date, 100, 100),
          ReturnDay(second, 100, 110),
          ReturnDay(third, 110, 120),
        ];
        final combined = [series, live];
        expect(partialPortfolioValueDates(live.map((d) => d.date), combined),
            isEmpty);
        expect(combineSeriesUnion(combined).twr, closeTo(.20, 1e-10));
      }
      final short = await load(type: type, start: third);
      expect(short.wallets[key]!.single.date, third);
      expect(short.cryptoInvested[key]!.single.zeroFrom, date);
    }
    for (final report in [
      await load(balance:'1'),
      await load(duplicate: true),
      await load(patch: {'end_cash_balance_cents': 1}),
      await load(patch: {'end_non_cash_balance_cents': 1}),
      await load(patch: {'net_market_flows_cents': 100}),
      await load(patch: {'provisional': true}),
      for (final kind in ['trades','transactions','holdings']) await load(activity: kind),
      await load(activity: 'transactions', start: third),
    ]) {
      for (final rows in [report.wallets, report.cryptoInvested]) {
        expect(zeroReports(rows[key]!), isEmpty);
      }
    }
  });

  test('a proven empty opening extends an aggregate without hiding a gap',
      () async {
    final end = DateTime.utc(2026, 1, 4);
    final wallets = [
      for (final id in ['ledger', 'new', 'unknown'])
        InvestmentAccount(
            Account(
                id: id,
                name: id,
                balance: '100',
                currency: 'EUR',
                accountType: 'crypto'),
            []),
    ];
    final report = await PortfolioReport.load(
      _BookReader((path, filters) {
        final id = filters['account_id'];
        final first = id == 'ledger' ? 1 : 3;
        final open = id == 'new' ? 0 : 10000;
        final close = id == 'new' ? 0 : 10000;
        return switch (path) {
          'balances' => [
              for (var day = first; day <= 4; day++) _balance(day, open, close)
            ],
          'holdings' => [
              for (var day = first; day <= 4; day++)
                _holding(day, close / 100, qty: id == 'new' ? '0' : '1'),
              _holding(first - 1, open / 100, qty: id == 'new' ? '0' : '1'),
            ],
          _ => [],
        };
      }),
      wallets,
      date,
      end,
    );
    const newKey = (account: 'new', currency: 'EUR');
    const unknownKey = (account: 'unknown', currency: 'EUR');
    const ledgerKey = (account: 'ledger', currency: 'EUR');
    const sol = (security: 'sol', currency: 'EUR');
    expect(report.wallets[newKey]!.first.date, date);
    expect(report.cryptoInvested[newKey]!.first.date, date);
    expect(report.positionWallets[('new', sol)]!.first.date, date);
    expect(report.wallets[unknownKey]!.first.date, DateTime.utc(2026, 1, 3));
    expect(
        combineSeriesUnion(
                [report.wallets[ledgerKey]!, report.wallets[newKey]!])
            .days
            .every((d) => d.verified),
        isTrue);
    expect(
        combineSeriesUnion(
                [report.wallets[ledgerKey]!, report.wallets[unknownKey]!])
            .days
            .first
            .verified,
        isFalse);
  });

  test('a broker statement opening is restored only from matching holdings',
      () async {
    final wallet = InvestmentAccount(
        Account(
            id: 'pea',
            name: 'Broker',
            balance: '110',
            currency: 'EUR',
            accountType: 'investment'),
        []);
    for (final closingMark in [110.0, 115.0]) {
      final report = await PortfolioReport.load(
        _BookReader((path, _) => switch (path) {
              'balances' => [
                  _balance(2, 10000, 10000),
                  _balance(3, 11000, 11000)
                ],
              'holdings' => [
                  _holding(1, 100),
                  _holding(2, 100),
                  _holding(3, closingMark)
                ],
              _ => [],
            }),
        [wallet],
        DateTime.utc(2026, 1, 2),
        DateTime.utc(2026, 1, 3),
      );
      const key = (account: 'pea', currency: 'EUR');
      final row = report.cryptoInvested[key]!.last;
      final verified = closingMark == 110.0;
      expect(row.verified, verified);
      expect(row.open, verified ? 10000 : 11000);
      expect(report.wallets[key]!.last.open, 11000);
    }
  });
  test('a deposit is capital and daily returns compound', () {
    final r = PeriodReturn([
      ReturnDay(date, 10000, 15000, inflow: 5000),
      ReturnDay(DateTime.utc(2026, 1, 2), 15000, 16500),
      ReturnDay(DateTime.utc(2026, 1, 3), 16500, 18150)
    ]);
    expect(r.gain, 3150);
    expect(r.deposits, 5000);
    expect(r.twr, closeTo(.21, 1e-10));
  });
  test(
      'paired wallet transfers conserve portfolio value and custody fee is a loss',
      () {
    final r = combineSeries([
      [ReturnDay(date, 10000, 4990, internal: -5000)],
      [ReturnDay(date, 10000, 15000, internal: 5000)]
    ]);
    expect(r.gain, -10);
    expect(r.deposits, 0);
    expect(r.twr, closeTo(-.0005, 1e-10));
  });
  test(
      'coverage starts when both wallets have observations; gaps suppress returns',
      () {
    final second = DateTime.utc(2026, 1, 2), fourth = DateTime.utc(2026, 1, 4);
    final r = combineSeries([
      [
        ReturnDay(date, 10, 10),
        ReturnDay(second, 10, 10),
        ReturnDay(fourth, 10, 10)
      ],
      [ReturnDay(second, 20, 20), ReturnDay(fourth, 20, 20)]
    ]);
    expect(r.days.first.date, second);
    expect(r.twr, isNull);
    expect(r.gain, isNull);
  });
  test('a reconstructed valuation cannot be reported as investment income', () {
    final r = PortfolioReport.walletDay({
      'date': '2026-01-01',
      'start_balance_cents': 500,
      'end_balance_cents': 20000,
      'currency': 'EUR',
      'net_market_flows_cents': 0
    }, [], [], {});
    expect(r.verified, false);
    expect(PeriodReturn([r]).twr, isNull);
  });
  test(
      'cash, crypto exposure and price changes remain distinct on an unmatched movement',
      () async {
    ApiConfig.setBaseUrl('https://sure.example.test');
    addTearDown(() => ApiConfig.setBaseUrl(ApiConfig.defaultBaseUrl));
    final client = MockClient((request) async {
      final path = request.url.pathSegments.last;
      final rows = switch (path) {
        'balances' => [
            {
              'date': '2026-01-02',
              'currency': 'EUR',
              'start_balance_cents': 10000,
              'end_balance_cents': 21000,
              'start_non_cash_balance_cents': 10000,
              'end_non_cash_balance_cents': 16000,
              'net_market_flows_cents': -2000,
            }
          ],
        'holdings' => [
            for (final i in [1, 2])
              {
                'date': '2026-01-0${i}',
                'id': '$i',
                'currency': 'EUR',
                'qty': '$i',
                'price': i == 1 ? '100' : '80',
                'amount': i == 1 ? '100' : '160',
                'security': {'id': 'btc', 'ticker': 'BTC'}
              }
          ],
        _ => [],
      };
      return http.Response(
          jsonEncode({
            path: rows,
            'pagination': {'total_pages': 1}
          }),
          200);
    });
    addTearDown(client.close);
    final wallet = InvestmentAccount(
        Account(
            id: 'w',
            name: 'Wallet',
            balance: '210',
            currency: 'EUR',
            accountType: 'crypto'),
        []);
    final report = await PortfolioReport.load(PortfolioReader(client, 'test'),
        [wallet], DateTime.utc(2026, 1, 2), DateTime.utc(2026, 1, 2));
    const key = (account: 'w', currency: 'EUR');
    final total = PeriodReturn(report.wallets[key]!);
    final invested = PeriodReturn(report.cryptoInvested[key]!);
    expect(total.days.single.close - invested.days.single.close, 5000);
    expect(total.gain, isNull);
    expect(invested.twr, isNull);
    final quote = report.quotes[('w', (security: 'btc', currency: 'EUR'))]!;
    expect(quote.change, closeTo(-.2, 1e-10));
    expect(quote.start, DateTime.utc(2026, 1, 1));
    expect(quote.end, DateTime.utc(2026, 1, 2));
  });
  test(
      'partial sale with fee reconciles quantity and net proceeds, across every page',
      () async {
    ApiConfig.setBaseUrl('https://sure.example.test');
    addTearDown(() => ApiConfig.setBaseUrl(ApiConfig.defaultBaseUrl));
    final count = <String, int>{};
    final client = MockClient((request) async {
      final path = request.url.pathSegments.last;
      count.update(path, (n) => n + 1, ifAbsent: () => 1);
      final current = request.url.queryParameters['page'] == '2';
      final rows = switch (path) {
        'balances' => [
            {
              'date': '2026-01-02',
              'currency': 'EUR',
              'start_balance_cents': 10000,
              'end_balance_cents': 10900,
              'net_market_flows_cents': 900
            }
          ],
        'trades' => [
            {
              'date': '2026-01-02',
              'id': 's',
              'account': {'id': 'w'},
              'security': {'id': 'x'},
              'qty': '-4',
              'amount': '-43.00',
              'currency': 'EUR',
              'amount_currency': 'EUR'
            }
          ],
        'holdings' => [
            {
              'date': current ? '2026-01-02' : '2026-01-01',
              'id': current ? '2' : '1',
              'currency': 'EUR',
              'qty': current ? '6' : '10',
              'price': current ? '11' : '10',
              'amount': current ? '66' : '100',
              'security': {'id': 'x', 'ticker': 'X'}
            }
          ],
        _ => []
      };
      return http.Response(
          jsonEncode({
            path: rows,
            'pagination': {'total_pages': path == 'holdings' ? 2 : 1}
          }),
          200);
    });
    final account = Account(
        id: 'w',
        name: 'W',
        balance: '109',
        currency: 'EUR',
        accountType: 'investment');
    final data = await PortfolioReport.load(
        PortfolioReader(client, 'test'),
        [InvestmentAccount(account, [])],
        DateTime.utc(2026, 1, 2),
        DateTime.utc(2026, 1, 2));
    final r = combineSeries(data.securities[(security: 'x', currency: 'EUR')]!);
    expect(r.gain, 900);
    expect(r.twr, closeTo(.09, 1e-10));
    expect(count['holdings'], 2);
  });

  test('spot precision differences disappear only below half a cent', () async {
    ApiConfig.setBaseUrl('https://sure.example.test');
    addTearDown(() => ApiConfig.setBaseUrl(ApiConfig.defaultBaseUrl));
    final client = MockClient((request) async {
      final path = request.url.pathSegments.last;
      final rows = switch (path) {
        'balances' => [
            for (final (day, open, close) in [
              (2, 0, 5000),
              (3, 5000, 5000),
              (4, 5000, 60000),
            ])
              {
                'date': '2026-01-0$day', 'currency': 'EUR',
                'start_balance_cents': open, 'end_balance_cents': close,
                'start_non_cash_balance_cents': open,
                'end_non_cash_balance_cents': close,
                'net_market_flows_cents': 0,
              },
          ],
        'holdings' => [
            for (final (day, qty, price, amount) in [
              (1, '-0.000000015', '50000', '-0.00075'),
              (2, '0.000999985', '50000', '49.99925'),
              (3, '0.000999996', '50000', '49.9998'),
              (4, '0.001000007', '600000', '600.0042'),
            ])
              {
                'id': '$day', 'date': '2026-01-0$day', 'currency': 'EUR',
                'qty': qty, 'price': price, 'amount': amount,
                'security': {'id': 'btc', 'ticker': 'BTC'},
              },
          ],
        'trades' => [
            {
              'date': '2026-01-02', 'currency': 'EUR',
              'amount_currency': 'EUR', 'qty': '0.001', 'amount': '50',
              'security': {'id': 'btc', 'ticker': 'BTC'},
            },
          ],
        _ => [],
      };
      return http.Response(jsonEncode({
        path: rows,
        'pagination': {'total_pages': 1},
      }), 200);
    });
    addTearDown(client.close);
    final wallet = InvestmentAccount(
      Account(id: 'w', name: 'Wallet', balance: '600', currency: 'EUR',
          accountType: 'crypto'),
      [],
    );
    final report = await PortfolioReport.load(PortfolioReader(client, 'test'),
        [wallet], DateTime.utc(2026, 1, 2), DateTime.utc(2026, 1, 4));
    const key = (account: 'w', currency: 'EUR');
    expect(report.cryptoInvested[key]!.map((day) => day.verified),
        [true, true, false]);
    expect(report.cryptoInvested[key]!.first.inflow, 5000);
  });

  test('partial return uses only the last contiguous reconciled period', () {
    final p = PeriodReturn([
      ReturnDay(DateTime.utc(2026, 1, 1), 10000, 11000, verified: true),
      ReturnDay(DateTime.utc(2026, 1, 2), 11000, 16000, verified: false),
      ReturnDay(DateTime.utc(2026, 1, 3), 16000, 17600, verified: true),
    ]);
    // Strict series stays null because of the unverified bridge day
    expect(p.gain, isNull);
    expect(p.twr, isNull);
    expect(p.latestVerifiedRun.days.length, 1);
    expect(p.hasEstimatedReturn, isTrue);
    expect(p.estimatedGain, 1600);
    expect(p.estimatedTwr, closeTo(0.10, 1e-10));
    expect(p.partialReturn.points.length, 1);
    final curve = p.estimateCurve();
    expect(curve.map((point) => point.day.date), [p.days[0].date, p.days[2].date]);
    expect(curve.first.rate, closeTo(0.10, 1e-10));
    expect(curve.last.rate, closeTo(0.21, 1e-10));
    expect(curve.last.capital, isNull);
  });

  test('combineSeriesUnion preserves full history across newer wallets and weekend gaps', () {
    final older = [
      ReturnDay(DateTime.utc(2026, 1, 1), 10000, 10500),
      ReturnDay(DateTime.utc(2026, 1, 2), 10500, 11000),
      // Weekend gap on Jan 3 for older wallet (e.g. IBKR)
    ];
    final newer = [
      // Newer wallet (e.g. OKX) joins on Jan 2 with opening balance 5000
      ReturnDay(DateTime.utc(2026, 1, 2), 5000, 5200),
      ReturnDay(DateTime.utc(2026, 1, 3), 5200, 5300),
    ];
    final combined = combineSeriesUnion([older, newer]);
    expect(combined.days.length, 3);
    expect(combined.days.first.date, DateTime.utc(2026, 1, 1));
    expect(combined.days.last.date, DateTime.utc(2026, 1, 3));
    expect(combined.gain, isNull);
    expect(combined.days.last.verified, isFalse);
    expect(combineSeriesUnion([older, []]).gain, isNull);
    expect(combined.days.last.close, 16300);
  });

  test('the estimate starts with observed accounts and skips later gaps', () {
    final second = date.add(const Duration(days: 1));
    final third = date.add(const Duration(days: 2));
    final fourth = date.add(const Duration(days: 3));
    final older = [
      ReturnDay(date, 10000, 11000),
      ReturnDay(second, 11000, 11000),
      ReturnDay(third, 11000, 12000),
      ReturnDay(fourth, 12000, 13200),
    ];
    final newer = [
      ReturnDay(second, 5000, 5500),
      ReturnDay(fourth, 5500, 6050),
    ];
    final series = [older, newer, <ReturnDay>[]];
    final exact = combineSeriesUnion(series);
    final estimate = estimateObservedPortfolioCurve(series);

    expect(exact.twr, isNull);
    expect(exact.estimateCurve(), isEmpty);
    expect(estimate.map((p) => p.day.date), [date, second, fourth]);
    expect(estimate.first.rate, closeTo(.10, 1e-10));
    expect(estimate[1].day.inflow, 5000);
    expect(estimate[1].rate, closeTo(.134375, 1e-10));
    expect(estimate.last.rate, closeTo(.2478125, 1e-10));
    expect(estimate.map((p) => p.capital), everyElement(isNull));
  });
}

JsonRow _balance(int day, int open, int close) => {
      'date': isoDay(DateTime.utc(2026, 1, day)),
      'currency': 'EUR',
      'start_balance_cents': open,
      'end_balance_cents': close,
      'start_cash_balance_cents': 0,
      'start_non_cash_balance_cents': open,
      'end_non_cash_balance_cents': close,
      'net_market_flows_cents': close - open,
    };

JsonRow _holding(int day, num amount, {String qty = '1'}) => {
      'id': '$day',
      'date': isoDay(DateTime.utc(2026, 1, day)),
      'currency': 'EUR',
      'qty': qty,
      'price': '${amount > 0 ? amount : 100}',
      'amount': '$amount',
      'security': {'id': 'sol', 'ticker': 'SOL'},
    };

class _BookReader implements PortfolioDataReader {
  const _BookReader(this.rows);
  final List<JsonRow> Function(String, Map<String, String>) rows;

  @override
  Future<List<JsonRow>> list(String path, Map<String, String> filters) async =>
      rows(path, filters);
}
