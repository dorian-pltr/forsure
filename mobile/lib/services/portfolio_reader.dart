import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api_config.dart';

typedef JsonRow = Map<String, dynamic>;

class PortfolioReader {
  PortfolioReader(this.client, this.token, {this.cancelled});
  final bool Function()? cancelled;
  final http.Client client;
  final String token;

  Future<JsonRow> get(String path, Map<String, String> query) async {
    final url = Uri.parse('${ApiConfig.baseUrl}/api/v1/$path')
        .replace(queryParameters: query);
    Future<http.Response> request() {
      if (cancelled?.call() == true) throw StateError('Superseded');
      return client
          .get(url, headers: ApiConfig.getAuthHeaders(token))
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
