import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sure_mobile/models/account.dart';
import 'package:sure_mobile/models/account_holding.dart';
import 'package:sure_mobile/services/api_config.dart';
import 'package:sure_mobile/services/investments_service.dart';

Account _account(String id,
        {String currency = 'EUR', String type = 'investment'}) =>
    Account(
      id: id,
      name: id,
      balance: '0',
      currency: currency,
      accountType: type,
    );

AccountHolding _holding(String symbol, String value,
        {String currency = 'EUR', String? securityId, String? name}) =>
    AccountHolding(
      id: symbol,
      date: DateTime(2026, 12, 4),
      quantity: '1',
      price: value,
      amount: value,
      ticker: symbol,
      securityId: securityId,
      securityName: name,
      currency: currency,
    );

http.Response _json(Object body) => http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  setUp(() => ApiConfig.setBaseUrl('https://sure.example.test'));
  tearDown(() => ApiConfig.setBaseUrl(ApiConfig.defaultBaseUrl));

  test('combines the same ticker across accounts and keeps currencies separate',
      () {
    final weights = InvestmentsService.weights([
      InvestmentAccount(_account('a'), [_holding('CRYPTO:BTC', '€1,234.50')]),
      InvestmentAccount(_account('b'), [
        _holding('BTC', '265,50 €'),
        _holding('ETF', '500,00 €'),
      ]),
      InvestmentAccount(_account('c', currency: 'USD'), [
        _holding('ETF', r'$10.00', currency: 'USD'),
      ]),
    ]);

    expect(weights.map((row) => (row.ticker, row.currency, row.percent)), [
      ('BTC', 'EUR', 75.0),
      ('ETF', 'EUR', 25.0),
      ('ETF', 'USD', 100.0),
    ]);
  });

  test('separates securities that share a ticker and currency', () {
    final weights = InvestmentsService.weights([
      InvestmentAccount(_account('a'), [
        _holding('ETF', '60 €', securityId: 'one', name: 'First fund'),
        _holding('ETF', '40 €', securityId: 'two', name: 'Second fund'),
      ]),
    ]);
    expect(weights.map((row) => (row.name, row.percent)), [
      ('First fund', 60.0),
      ('Second fund', 40.0),
    ]);
  });

  test('omits a currency from allocation if its snapshot is incomplete', () {
    final weights = InvestmentsService.weights([
      InvestmentAccount(_account('a'), [_holding('ETF', '50 €')]),
      InvestmentAccount(_account('b'), null),
    ]);
    expect(weights, isEmpty);
  });

  test('reads active investment holdings with their cost basis', () async {
    final requested = <String>[];
    final service = InvestmentsService(client: MockClient((request) async {
      final query = request.url.queryParameters;
      if (request.url.path == '/api/v1/accounts') {
        return _json({
          'accounts': [
            for (final (id, type, status, excluded) in [
              ('broker', 'investment', 'active', false),
              ('wallet', 'crypto', 'active', false),
              ('ignored', 'crypto', 'active', true),
              ('closed', 'investment', 'closed', false),
              ('cash', 'depository', 'active', false),
            ])
              {
                'id': id,
                'name': id,
                'currency': 'EUR',
                'balance': '500.00',
                'account_type': type,
                'status': status,
                'exclude_from_reports': excluded,
              },
          ],
          'pagination': {'total_pages': 1},
        });
      }
      final account = query['account_id']!;
      requested.add(account);
      return _json({
        'holdings': [
          {
            'id': account,
            'date': '2026-12-04',
            'qty': '1',
            'price': '500.00 €',
            'amount': '500.00 €',
            'avg_cost': account == 'broker' ? '400.00 €' : null,
            'currency': 'EUR',
            'security': {'ticker': account == 'broker' ? 'ETF' : 'BTC'},
          },
        ],
        'pagination': {'total_pages': 1},
      });
    }));
    final positions = await service.positions('test');
    expect(requested, unorderedEquals(['broker', 'wallet']));
    expect(positions.map((entry) => entry.positions!.single.averageCost),
        ['400.00 €', null]);
  });

  test('uses the previous closing value and every page of daily market flows',
      () async {
    final requested = <Map<String, String>>[];
    final service = InvestmentsService(client: MockClient((request) async {
      final query = request.url.queryParameters;
      requested.add(query);
      final opening = query['start_date'] == null;
      final second = query['page'] == '2';
      return _json({
        'balances': [
          {
            'id': 'balance',
            'date':
                opening ? '2025-12-31' : (second ? '2026-01-02' : '2026-01-03'),
            'currency': 'EUR',
            'balance': '€100.00',
            'end_balance_cents': opening ? 10000 : 1000000,
            'net_market_flows_cents': opening ? 99999 : (second ? -200 : 700),
          },
        ],
        'pagination': {'total_pages': opening ? 1 : 2},
      });
    }));
    final returns = await service.performance(
      accounts: [InvestmentAccount(_account('a'), [])],
      token: 'test',
      start: DateTime(2026, 1, 1),
      end: DateTime(2026, 1, 3),
    );
    expect(requested.first['end_date'], '2025-12-31');
    expect(requested.last['page'], '2');
    expect(returns.single.openingValue, 10000);
    expect(returns.single.marketChange, 500);
    expect(returns.single.percent, 5);
  });
}
