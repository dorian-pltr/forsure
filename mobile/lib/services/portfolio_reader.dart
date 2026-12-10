import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api_config.dart';

import 'portfolio_report.dart';

export 'portfolio_report.dart' show JsonRow;

class PortfolioReader implements PortfolioDataReader {
  PortfolioReader(this.client, String token, {this.cancelled})
      : _baseUrl = ApiConfig.baseUrl,
        _headers = ApiConfig.getAuthHeaders(token);
  final bool Function()? cancelled;
  final http.Client client;
  final String _baseUrl;
  final Map<String, String> _headers;

  Future<JsonRow> get(String path, Map<String, String> query) async {
    final url = Uri.parse('$_baseUrl/api/v1/$path')
        .replace(queryParameters: query);
    Future<http.Response> request() {
      if (cancelled?.call() == true) throw StateError('Superseded');
      return client
          .get(url, headers: _headers)
          .timeout(const Duration(seconds: 30));
    }

    var response = await request();
    if (response.statusCode == 429) {
      final wait = int.tryParse(response.headers['retry-after'] ?? '');
      if (wait != null && wait >= 0 && wait <= 30) {
        await Future<void>.delayed(Duration(seconds: wait));
        response = await request();
      }
    }
    if (response.statusCode != 200)
      throw http.ClientException('HTTP ${response.statusCode}');
    return jsonDecode(utf8.decode(response.bodyBytes)) as JsonRow;
  }

  @override
  Future<List<JsonRow>> list(String path, Map<String, String> filters,
      {String? key}) async {
    final result = <JsonRow>[];
    var page = 1;
    var pages = 1;
    do {
      final data =
          await get(path, {...filters, 'page': '$page', 'per_page': '100'});
      result.addAll((data[key ?? path] as List).cast<JsonRow>());
      pages = (data['pagination']?['total_pages'] as num?)?.toInt() ?? 1;
      page++;
    } while (page <= pages);
    return result;
  }
}
