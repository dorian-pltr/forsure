import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/scenario_set.dart';
import '../models/wealth_projection.dart';

/// Persists saved wealth projection scenarios locally per server and user.
class ProjectionStorage {
  const ProjectionStorage(this.scopeKey);

  final String scopeKey;
  String get _storageKey => 'wealth_projections.$scopeKey';

  Future<ScenarioSet<ProjectionInputs>> loadSet() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return const ScenarioSet();
      return fireScenarios(jsonDecode(raw));
    } catch (_) {
      return const ScenarioSet();
    }
  }

  Future<List<ProjectionInputs>> loadScenarios() async =>
      (await loadSet()).scenarios.map((scenario) => scenario.inputs).toList();

  Future<bool> saveSet(ScenarioSet<ProjectionInputs> scenarios) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.setString(
          _storageKey, jsonEncode(scenarios.toJson(encodeFire)));
    } catch (_) {
      return false;
    }
  }
}
