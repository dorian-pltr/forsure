import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/fee_analysis.dart';
import '../models/wealth_projection.dart';
import 'api_config.dart';

class ForSureRemoteState {
  const ForSureRemoteState({
    required this.updatedAt,
    required this.targets,
    required this.projections,
    required this.feeConfig,
  });

  final DateTime? updatedAt;
  final Map<String, double> targets;
  final List<ProjectionInputs> projections;
  final FeeRateConfig feeConfig;

  factory ForSureRemoteState.fromJson(Map<String, dynamic> json) {
    final targets = <String, double>{};
    final rawTargets = json['targets'];
    if (rawTargets is Map) {
      for (final entry in rawTargets.entries) {
        final key = entry.key.toString().trim().toUpperCase();
        final value = entry.value is num
            ? (entry.value as num).toDouble()
            : double.tryParse('${entry.value}');
        if (key.isNotEmpty && value != null && value.isFinite && value >= 0) {
          targets[key] = value;
        }
      }
    }

    final projections = <ProjectionInputs>[];
    final rawProjections = json['projections'];
    if (rawProjections is List) {
      for (final item in rawProjections) {
        final parsed = ProjectionInputs.fromJson(item);
        if (parsed != null) projections.add(parsed);
      }
    }

    return ForSureRemoteState(
      updatedAt: json['updated_at'] is String
          ? DateTime.tryParse(json['updated_at'] as String)
          : null,
      targets: targets,
      projections: projections,
      feeConfig: FeeRateConfig.fromJson(json['fee_config']),
    );
  }
}

/// Optional, graceful-degradation sync client for `/api/v1/forsure_state`.
///
/// On servers without the ForSure state initializer (e.g. vanilla upstream
/// Sure), 404/405/501 responses are cached for the session so the app stays
/// 100% local with zero user-facing errors.
class ForSureStateSync {
  ForSureStateSync({http.Client? client})
      : _client = client ?? http.Client(),
        _ownsClient = client == null;

  static final ForSureStateSync instance = ForSureStateSync();

  final http.Client _client;
  final bool _ownsClient;
  final Set<String> _unsupportedBaseUrls = {};

  void close() {
    if (_ownsClient) _client.close();
  }

  void resetUnsupportedCache() => _unsupportedBaseUrls.clear();

  Uri _endpoint() => Uri.parse('${ApiConfig.baseUrl}/api/v1/forsure_state');

  Future<ForSureRemoteState?> fetchState({required String accessToken}) async {
    final base = ApiConfig.baseUrl;
    if (base.isEmpty || _unsupportedBaseUrls.contains(base)) return null;
    try {
      final response = await _client
          .get(_endpoint(), headers: ApiConfig.getAuthHeaders(accessToken))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 404 ||
          response.statusCode == 405 ||
          response.statusCode == 501) {
        _unsupportedBaseUrls.add(base);
        return null;
      }
      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map) return null;
      return ForSureRemoteState.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      return null;
    }
  }

  Future<bool> pushPatch({
    required String accessToken,
    Map<String, double>? targets,
    List<ProjectionInputs>? projections,
    FeeRateConfig? feeConfig,
  }) async {
    final base = ApiConfig.baseUrl;
    if (base.isEmpty || _unsupportedBaseUrls.contains(base)) return false;
    final payload = <String, dynamic>{
      if (targets != null) 'targets': targets,
      if (projections != null)
        'projections': [for (final p in projections) p.toJson()],
      if (feeConfig != null) 'fee_config': feeConfig.toJson(),
    };
    if (payload.isEmpty) return true;

    try {
      final response = await _client
          .put(
            _endpoint(),
            headers: ApiConfig.getAuthHeaders(accessToken),
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 404 ||
          response.statusCode == 405 ||
          response.statusCode == 501) {
        _unsupportedBaseUrls.add(base);
        return false;
      }
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}
