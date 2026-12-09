import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/wealth_projection.dart';

/// Persists saved wealth projection scenarios locally per server & user.
class ProjectionStorage {
  const ProjectionStorage(this.scopeKey);

  final String scopeKey;

  String get _storageKey => 'wealth_projections.$scopeKey';

  Future<List<ProjectionInputs>> loadScenarios() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .map(ProjectionInputs.fromJson)
          .whereType<ProjectionInputs>()
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  Future<bool> saveScenarios(List<ProjectionInputs> scenarios) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode([
        for (final scenario in scenarios) scenario.toJson(),
      ]);
      return prefs.setString(_storageKey, encoded);
    } catch (_) {
      return false;
    }
  }
}
