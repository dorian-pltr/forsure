import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sure_mobile/services/cache_repository.dart';
import 'package:sure_mobile/services/security_market_service.dart';

Map<String, dynamic> quote(String date, String price,
        {String currency = 'EUR', bool carried = false}) =>
    {
      'date': date,
      'price_amount': price,
      'currency': currency,
      'security': {'id': 'demo'},
      'carried_forward': carried,
    };

http.Response prices(List<Map<String, dynamic>> rows, {int pages = 1}) =>
    http.Response(
        jsonEncode({
          'security_prices': rows,
          'pagination': {'total_pages': pages},
        }),
        200);

void main() {
  final start = DateTime.utc(2026, 1, 1);
  final end = DateTime.utc(2026, 1, 10);

  test('reads every page and keeps only actual quotes for the requested period',
      () async {
    final cache = CacheRepository(persistence: MemoryCachePersistence());
    final pages = <String>[];
    final service = SecurityMarketService(MockClient((request) async {
      final query = request.url.queryParameters;
      expect(request.url.path, '/api/v1/security_prices');
      expect(query, containsPair('security_id', 'demo'));
      expect(query, containsPair('currency', 'EUR'));
      expect(query, containsPair('start_date', '2026-01-01'));
      expect(query, containsPair('end_date', '2026-01-10'));
      expect(query, containsPair('provisional', 'false'));
      expect(query, containsPair('carried_forward', 'false'));
      pages.add(query['page']!);
      return query['page'] == '1'
          ? prices([
              quote('2026-01-11', '1000'),
              quote('2026-01-10', '43.125'),
              quote('2026-01-10', '500'),
              quote('2026-01-09', '1', currency: 'USD'),
            ], pages: 2)
          : prices([
              quote('2026-01-08', '70', carried: true),
              quote('2026-01-05', '40.75'),
            ], pages: 2);
    }), cache);

    final result = await service.quotes('demo', 'EUR', start, end, 'token');
    expect(result.currency, 'EUR');
    expect(result.points, [
      (date: DateTime.utc(2026, 1, 5), price: 40.75),
      (date: end, price: 43.125),
    ]);
    expect(pages, ['1', '2']);
    expect((await service.cachedQuotes('demo', 'EUR', start, end))!.points,
        result.points);
    expect(await service.cachedQuotes('demo', 'USD', start, end), isNull);
  });

  test('uses the available quote currency without combining two currencies',
      () async {
    final requests = <String?>[];
    final service = SecurityMarketService(MockClient((request) async {
      final currency = request.url.queryParameters['currency'];
      requests.add(currency);
      if (currency != null) return prices([]);
      return prices([
        quote('2026-01-10', '43', currency: 'USD'),
        quote('2026-01-09', '1', currency: 'GBP'),
        quote('2026-01-05', '40', currency: 'USD'),
      ]);
    }), CacheRepository(persistence: MemoryCachePersistence()));
    final result = await service.quotes('demo', 'EUR', start, end, 'token');
    expect(requests, ['EUR', null]);
    expect(result.currency, 'USD');
    expect(result.points.map((quote) => quote.price), [40, 43]);
  });

  test('supplements missing market quotes without replacing market prices',
      () async {
    final cache = CacheRepository(persistence: MemoryCachePersistence());
    final requests = <String>[];
    final service = SecurityMarketService(MockClient((request) async {
      requests.add(request.url.path);
      if (request.url.path == '/api/v1/holdings') {
        final query = request.url.queryParameters;
        expect(query, containsPair('account_id', 'ledger'));
        expect(query, containsPair('security_id', 'demo'));
        expect(query, containsPair('portfolio_view', 'history'));
        expect(query, containsPair('start_date', '2026-01-01'));
        expect(query, containsPair('end_date', '2026-01-10'));
        return http.Response(
            jsonEncode({
              'holdings': [
                for (var day = 1; day <= 10; day++)
                  {
                    'date': '2026-01-${day.toString().padLeft(2, '0')}',
                    'qty': '1',
                    'price': '${90 + day}',
                    if (day == 2 || day == 3) 'price_date': '2026-01-02',
                    'currency': 'EUR',
                    'security': {'id': 'demo'},
                  },
              ],
              'pagination': {'total_pages': 1},
            }),
            200);
      }
      expect(request.url.path, '/api/v1/security_prices');
      expect(request.url.queryParameters, containsPair('currency', 'EUR'));
      return prices([quote('2026-01-10', '999')]);
    }), cache);

    final result = await service.quotes('demo', 'EUR', start, end, 'token',
        accountId: 'ledger');
    expect(result.currency, 'EUR');
    expect(result.points.length, 10);
    expect(result.points.first, (date: DateTime.utc(2026, 1, 1), price: 91.0));
    expect(result.points.last, (date: end, price: 999.0));
    expect(result.usesValuations, isTrue);
    expect(result.estimatedDates, contains(start));
    expect(result.estimatedDates, isNot(contains(DateTime.utc(2026, 1, 2))));
    expect(result.estimatedDates, contains(DateTime.utc(2026, 1, 3)));
    expect(result.estimatedDates, isNot(contains(end)));
    expect(
        (await service.cachedQuotes('demo', 'EUR', start, end,
                accountId: 'ledger'))!
            .points,
        result.points);
    expect(await service.cachedQuotes('demo', 'EUR', start, end), isNull);
    expect(requests, ['/api/v1/security_prices', '/api/v1/holdings']);
  });

  test('does not read wallet history when direct quotes cover the period',
      () async {
    final shortEnd = DateTime.utc(2026, 1, 2);
    final requests = <String>[];
    final service = SecurityMarketService(MockClient((request) async {
      requests.add(request.url.path);
      return prices([
        quote('2026-01-01', '90'),
        quote('2026-01-02', '100'),
      ]);
    }), CacheRepository(persistence: MemoryCachePersistence()));

    final result = await service.quotes('demo', 'EUR', start, shortEnd, 'token',
        accountId: 'ledger');
    expect(result.points.length, 2);
    expect(result.usesValuations, isFalse);
    expect(requests, ['/api/v1/security_prices']);
  });

  test('discards a response started under a previous cache scope', () async {
    final cache = CacheRepository(persistence: MemoryCachePersistence());
    final request = Completer<void>();
    final response = Completer<http.Response>();
    final service = SecurityMarketService(MockClient((_) {
      request.complete();
      return response.future;
    }), cache);

    final fetching = service.quotes('demo', 'EUR', start, end, 'token');
    final checked = expectLater(fetching, throwsStateError);
    await request.future;
    cache.setScope(baseUrl: 'https://other.invalid', userId: 'other');
    response.complete(prices([quote('2026-01-10', '43')]));
    await checked;
    expect(await service.cachedQuotes('demo', 'EUR', start, end), isNull);
  });
}
