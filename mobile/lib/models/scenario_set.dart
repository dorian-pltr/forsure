import 'wealth_projection.dart';

class SavedScenario<T> {
  const SavedScenario(this.id, this.name, this.inputs);

  final String id;
  final String name;
  final T inputs;
}

class ScenarioSet<T> {
  const ScenarioSet({this.activeId, this.scenarios = const []});

  final String? activeId;
  final List<SavedScenario<T>> scenarios;

  SavedScenario<T>? find(String? id) =>
      scenarios.where((item) => item.id == id).firstOrNull;
  SavedScenario<T>? get active => find(activeId);

  Map<String, Object?> toJson(
          Map<String, Object?> Function(SavedScenario<T>) encode) =>
      {'active_id': activeId, 'scenarios': scenarios.map(encode).toList()};
}

ScenarioSet<ProjectionInputs> fireScenarios(Object? raw) {
  final List<dynamic> rows = switch (raw) {
    {'scenarios': final List list} => list,
    final List list => list,
    _ => const [],
  };
  final scenarios = rows
      .map(ProjectionInputs.fromJson)
      .whereType<ProjectionInputs>()
      .map((inputs) => SavedScenario(inputs.id, inputs.name, inputs))
      .toList();
  return ScenarioSet(
    activeId: raw is Map
        ? raw['active_id'] as String?
        : (scenarios.length == 1 ? scenarios.single.id : null),
    scenarios: scenarios,
  );
}

Map<String, double> readWeights(Object? raw) => {
      if (raw is Map)
        for (final entry in raw.entries)
          if (entry.key is String &&
              entry.value is num &&
              (entry.value as num).isFinite &&
              entry.value >= 0 &&
              entry.value <= 100)
            (entry.key as String).toUpperCase():
                (entry.value as num).toDouble(),
    };

ScenarioSet<Map<String, double>> allocationScenarios(Object? raw) {
  if (raw case {'scenarios': final List list, 'active_id': final String? id}) {
    return ScenarioSet(
      activeId: id,
      scenarios: [
        for (final item in list)
          if (item
              case {
                'id': final String id,
                'name': final String name,
                'weights': final Map weights
              })
            SavedScenario(id, name, readWeights(weights)),
      ],
    );
  }
  final weights = readWeights(raw);
  if (weights.isEmpty) return const ScenarioSet();
  return ScenarioSet(activeId: 'default', scenarios: [
    SavedScenario('default', '', weights),
  ]);
}

Map<String, Object?> encodeFire(SavedScenario<ProjectionInputs> scenario) =>
    scenario.inputs.copyWith(id: scenario.id, name: scenario.name).toJson();

Map<String, Object?> encodeAllocation(
        SavedScenario<Map<String, double>> scenario) =>
    {
      'id': scenario.id,
      'name': scenario.name,
      'weights': {
        for (final entry in scenario.inputs.entries)
          if (entry.value > 0) entry.key: entry.value,
      },
    };
