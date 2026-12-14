import 'package:http/http.dart' as http;

import '../models/portfolio_history.dart';
import 'cache_repository.dart';
import 'portfolio_reader.dart';

typedef SecurityQuote = ({DateTime date, double price});
typedef SecurityQuoteSeries = ({
  String currency,
  List<SecurityQuote> points,
  bool usesValuations,
  Set<DateTime> estimatedDates,
});

class SecurityProfile {
  SecurityProfile.fromJson(JsonRow json)
      : exchange = _text(json['exchange_name']) ??
            _text(json['exchange_operating_mic']),
        countryCode = _text(json['country_code']),
        website = _website(json['website_url']);

  final String? exchange, countryCode;
  final Uri? website;

  static String? _text(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;

  static Uri? _website(Object? value) {
    final uri = Uri.tryParse(_text(value) ?? '');
    if (uri == null || uri.host.isEmpty || uri.userInfo.isNotEmpty) return null;
    return uri.scheme == 'https' || uri.scheme == 'http' ? uri : null;
  }
}

/// Reads title metadata and closing prices from the selected Sure instance.
class SecurityMarketService {
  SecurityMarketService(this._client, this._cache);

  final http.Client _client;
  final CacheRepository _cache;

  int get generation => _cache.generation;

  String _quoteKey(String securityId, String currency, DateTime start,
          DateTime end, String? accountId) =>
      'security:quote-series-v4:$securityId:$currency:${accountId ?? 'market'}:${isoDay(start)}:${isoDay(end)}';

  Future<SecurityQuoteSeries?> cachedQuotes(
      String securityId, String currency, DateTime start, DateTime end,
      {String? accountId}) async {
    final session = generation;
    final snapshot = await _cache.read(
        _quoteKey(securityId, currency, start, end, accountId),
        allowExpired: true);
    if (generation != session || snapshot?.payload is! List) return null;
    return _decodeQuotes(snapshot!.payload, securityId, currency, start, end);
  }

  Future<SecurityQuoteSeries> quotes(String securityId, String currency,
      DateTime start, DateTime end, String token,
      {bool forceRefresh = false, String? accountId}) async {
    final preferredCurrency = currency.toUpperCase();
    final session = generation;
    final reader =
        PortfolioReader(_client, token, cancelled: () => generation != session);
    final filters = {
      'security_id': securityId,
      'start_date': isoDay(start),
      'end_date': isoDay(end),
      'provisional': 'false',
      'carried_forward': 'false',
    };
    return _cache.fetchAndCache(
      _quoteKey(securityId, currency, start, end, accountId),
      fetcher: () async {
        final preferred = await reader.list('security_prices', {
          ...filters,
          'currency': preferredCurrency,
        });
        final series =
            _decodeQuotes(preferred, securityId, preferredCurrency, start, end);
        final expectedDays = end.difference(start).inDays + 1;
        if (accountId != null && series.points.length < expectedDays) {
          try {
            final holdings = await reader.list('holdings', {
              'account_id': accountId,
              'security_id': securityId,
              'portfolio_view': 'history',
              'start_date': isoDay(start),
              'end_date': isoDay(end),
            });
            final supplemented = [
              ...preferred,
              for (final row in holdings)
                if (row['currency'] == preferredCurrency)
                  {
                    'date': row['date'],
                    'price_amount': row['price'],
                    'currency': row['currency'],
                    'security': row['security'],
                    'valuation': true,
                    'price_date': row['price_date'],
                    'estimated': row['carried_forward'] == true ||
                        row['provisional'] == true,
                  },
            ];
            final fallbackSeries = _decodeQuotes(
                supplemented, securityId, preferredCurrency, start, end);
            if (fallbackSeries.currency == preferredCurrency &&
                fallbackSeries.points.length > series.points.length) {
              return supplemented;
            }
          } on Exception catch (_) {
            // Provider closing prices remain usable when the positions-only
            // fallback is unavailable or incomplete.
          }
        }
        if (series.currency == preferredCurrency && series.points.isNotEmpty) {
          return preferred;
        }
        return reader.list('security_prices', filters);
      },
      decode: (data) => _decodeQuotes(data, securityId, currency, start, end),
      ttl: CacheTtls.investmentsReport,
      tags: const [CacheTags.investments],
      forceRefresh: forceRefresh,
    );
  }

  Future<SecurityProfile> profile(String securityId, String token) async {
    final session = generation;
    final reader =
        PortfolioReader(_client, token, cancelled: () => generation != session);
    final key = 'security:profile:$securityId';
    try {
      return await _cache.fetchAndCache(
        key,
        fetcher: () =>
            reader.get('securities/${Uri.encodeComponent(securityId)}', {}),
        decode: (data) => SecurityProfile.fromJson(data as JsonRow),
        ttl: CacheTtls.references,
        tags: const [CacheTags.references],
      );
    } catch (_) {
      if (generation != session) rethrow;
      final cached = await _cache.read(key, allowExpired: true);
      if (generation != session || cached?.payload is! Map) rethrow;
      return SecurityProfile.fromJson(cached!.payload as JsonRow);
    }
  }

  static SecurityQuoteSeries _decodeQuotes(Object? payload, String securityId,
      String currency, DateTime start, DateTime end) {
    final preferred = currency.toUpperCase();
    final byCurrency =
        <String, Map<DateTime, ({double price, bool valuation, bool estimated})>>{};
    for (final row in (payload as List).whereType<JsonRow>()) {
      final security = row['security'];
      final quoteCurrency = row['currency']?.toString().trim().toUpperCase();
      if (security is! Map ||
          security['id']?.toString() != securityId ||
          quoteCurrency == null ||
          quoteCurrency.isEmpty ||
          row['carried_forward'] == true ||
          row['provisional'] == true) {
        continue;
      }
      final rawDate = DateTime.tryParse('${row['date']}');
      final price = double.tryParse('${row['price_amount']}');
      if (rawDate == null || price == null || !price.isFinite || price <= 0) {
        continue;
      }
      final date = dayOf(rawDate);
      if (!date.isBefore(start) && !date.isAfter(end)) {
        // The API orders same-day records newest first.
        final valuation = row['valuation'] == true;
        final priced = DateTime.tryParse('${row['price_date']}');
        final estimated = valuation &&
            (row['estimated'] == true || priced == null || dayOf(priced) != date);
        byCurrency.putIfAbsent(quoteCurrency, () => {}).putIfAbsent(
            date, () => (price: price, valuation: valuation, estimated: estimated));
      }
    }
    if (byCurrency.isEmpty) {
      return (currency: preferred, points: [], usesValuations: false,
          estimatedDates: <DateTime>{});
    }
    final currencies = byCurrency.keys.toList()
      ..sort((a, b) {
        final count = byCurrency[b]!.length.compareTo(byCurrency[a]!.length);
        return count == 0 ? a.compareTo(b) : count;
      });
    final selected =
        byCurrency.containsKey(preferred) ? preferred : currencies.first;
    final points = [
      for (final entry in byCurrency[selected]!.entries)
        (date: entry.key, price: entry.value.price),
    ]..sort((a, b) => a.date.compareTo(b.date));
    return (
      currency: selected,
      points: points,
      usesValuations: byCurrency[selected]!.values.any((q) => q.valuation),
      estimatedDates: {
        for (final entry in byCurrency[selected]!.entries)
          if (entry.value.estimated) entry.key,
      },
    );
  }
}
