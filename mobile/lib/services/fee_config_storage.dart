import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/fee_analysis.dart';

class FeeConfigStorage {
  const FeeConfigStorage(this.scopeKey);

  final String scopeKey;

  String get _storageKey => 'fee_config.$scopeKey';

  Future<FeeRateConfig> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return const FeeRateConfig();
      return FeeRateConfig.fromJson(jsonDecode(raw));
    } catch (_) {
      return const FeeRateConfig();
    }
  }

  Future<bool> save(FeeRateConfig config) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.setString(_storageKey, jsonEncode(config.toJson()));
    } catch (_) {
      return false;
    }
  }
}
