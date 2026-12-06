import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/cash_flow.dart';
import 'api_config.dart';
import 'cache_repository.dart';
import 'transactions_service.dart';

/// Fetches server-calculated cash flow from `GET /api/v1/cash_flow`.
class CashFlowService {
  CashFlowService({http.Client? client})
      : _client = client ?? http.Client(),
        _ownsClient = client == null;

  final http.Client _client;

  /// Only a client this service created is closed by [close]; an injected
  /// one belongs to the caller.
  final bool _ownsClient;

  /// Releases the HTTP client's pooled connections if this service owns it.
  void close() {
    if (_ownsClient) _client.close();
  }

  /// The family's month start day (1..28) from `GET /api/v1/family_settings`,
  /// which the web's "This month" / "Last month" presets follow.
  ///
  /// Returns `{'success': true, 'month_start_day': int}` or
  /// `{'success': false, 'error': …}` (`'unauthorized'` on 401).
  Future<Map<String, dynamic>> getMonthStartDay({
    required String accessToken,
    bool forceRefresh = false,
  }) async {
    const cacheKey = 'ref:family_month_start_day';
    if (!forceRefresh && _ownsClient) {
      final cached = await CacheRepository.instance.read(cacheKey);
      if (cached != null &&
          cached.isFreshAt(DateTime.now()) &&
          cached.payload is int) {
        return {'success': true, 'month_start_day': cached.payload as int};
      }
    }
    final url = Uri.parse('${ApiConfig.baseUrl}/api/v1/family_settings');
    try {
      final response = await _client
          .get(url, headers: ApiConfig.getAuthHeaders(accessToken))
          .timeout(const Duration(seconds: 30));
      if (response.statusCode == 401) {
        return {'success': false, 'error': 'unauthorized'};
      }
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final day = data is Map ? data['month_start_day'] : null;
        if (day is int && day >= 1 && day <= 28) {
          if (_ownsClient) {
            unawaited(CacheRepository.instance.write(
              cacheKey,
              day,
              ttl: CacheTtls.references,
              maxAge: CacheTtls.longMaxAge,
              tags: const [CacheTags.references],
            ));
          }
          return {'success': true, 'month_start_day': day};
        }
      }
      return {'success': false, 'error': 'Failed to load family settings'};
    } catch (_) {
      if (_ownsClient) {
        final fallback = await CacheRepository.instance
            .read(cacheKey, allowExpired: true);
        if (fallback?.payload is int) {
          return {'success': true, 'month_start_day': fallback!.payload as int};
        }
      }
      return {'success': false, 'error': 'Failed to load family settings'};
    }
  }

  /// Loads the category cash flow graph for an explicit date range
  /// (`view=sankey&start_date=…&end_date=…`), so every preset period uses the
  /// same server aggregation the web Sankey and spending views use.
  ///
  /// Returns `{'success': true, 'report': CashFlowReport}` or
  /// `{'success': false, 'error': …}` (`'unauthorized'` on 401), matching the
  /// other mobile services.
  Future<Map<String, dynamic>> getCashFlow({
    required String accessToken,
    required CashFlowDateRange range,
    bool forceRefresh = false,
  }) async {
    final cacheKey = 'cash_flow:${range.startIso}:${range.endIso}';
    if (!forceRefresh && _ownsClient) {
      final cached = await CacheRepository.instance.read(cacheKey);
      if (cached != null &&
          cached.isFreshAt(DateTime.now()) &&
          cached.payload is Map) {
        return {
          'success': true,
          'report': CashFlowReport.fromJson(
              Map<String, dynamic>.from(cached.payload as Map)),
          'from_cache': true,
        };
      }
    }

    final url = Uri.parse('${ApiConfig.baseUrl}/api/v1/cash_flow').replace(
      queryParameters: {
        'view': 'sankey',
        'start_date': range.startIso,
        'end_date': range.endIso,
      },
    );

    try {
      final response = await _client
          .get(url, headers: ApiConfig.getAuthHeaders(accessToken))
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is! Map) {
          return {'success': false, 'error': 'Unexpected cash flow response'};
        }
        final map = Map<String, dynamic>.from(data);
        if (_ownsClient) {
          unawaited(CacheRepository.instance.write(
            cacheKey,
            map,
            ttl: CacheTtls.cashFlow,
            maxAge: CacheTtls.longMaxAge,
            tags: const [CacheTags.cashFlow, CacheTags.transactions],
          ));
        }
        return {
          'success': true,
          'report': CashFlowReport.fromJson(map),
        };
      } else if (response.statusCode == 401) {
        return {'success': false, 'error': 'unauthorized'};
      } else {
        return {
          'success': false,
          'error': TransactionsService.errorMessageFromResponseBody(
            response.body,
            fallback: 'Failed to load cash flow',
          ),
        };
      }
    } catch (e) {
      if (_ownsClient) {
        final fallback = await CacheRepository.instance
            .read(cacheKey, allowExpired: true);
        if (fallback?.payload is Map) {
          return {
            'success': true,
            'report': CashFlowReport.fromJson(
                Map<String, dynamic>.from(fallback!.payload as Map)),
            'from_cache': true,
          };
        }
      }
      return {
        'success': false,
        'error': 'Unable to load cash flow. Please try again later.',
      };
    }
  }
}
