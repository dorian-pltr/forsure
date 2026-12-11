import 'package:flutter/foundation.dart';

import '../models/scenario_set.dart';
import 'forsure_state_sync.dart';

/// Edits live in this controller. Only the explicit commands call the store.
class ScenarioEditor<T> extends ChangeNotifier {
  ScenarioEditor({required this.initial, required this.persist});

  final T Function() initial;
  final Future<ForSureSaveResult> Function(ScenarioSet<T>, int) persist;
  ScenarioSet<T> _saved = const ScenarioSet();
  ScenarioSet<T> get saved => _saved;
  int _revision = 0;
  int? _draftRevision;
  String? _selectedId;
  T? _draft;
  bool _saving = false;
  bool _disposed = false;
  bool get saving => _saving;
  bool get dirty => _draftRevision != null;
  bool get changedElsewhere => dirty && _draftRevision != _revision;
  SavedScenario<T>? get selected => _saved.find(_selectedId);
  T get inputs => _draft ?? selected?.inputs ?? initial();

  void receive(ScenarioSet<T> saved, int revision) {
    final activeChanged = _saved.activeId != saved.activeId;
    _saved = saved;
    _revision = revision;
    if (!dirty && !_saving && (selected == null || activeChanged)) {
      _selectedId =
          saved.active?.id ?? selected?.id ?? saved.scenarios.firstOrNull?.id;
    }
    notifyListeners();
  }

  void edit(T inputs) {
    if (_saving) return;
    _draftRevision ??= _revision;
    _draft = inputs;
    notifyListeners();
  }

  void select(String? id) {
    if (_saving) return;
    _selectedId = id;
    _draft = null;
    _draftRevision = null;
    notifyListeners();
  }

  Future<ForSureSaveResult> save({String? newName}) async {
    final existing = selected;
    final copy = newName != null || existing == null;
    if (!copy && changedElsewhere) return ForSureSaveResult.conflict;
    final id =
        copy ? 'sc_${DateTime.now().microsecondsSinceEpoch}' : existing.id;
    final item = SavedScenario(id, newName ?? existing?.name ?? '', inputs);
    final scenarios = [
      for (final scenario in _saved.scenarios)
        if (scenario.id == id) item else scenario,
      if (copy) item,
    ];
    return _write(
        ScenarioSet(activeId: _saved.activeId, scenarios: scenarios), id);
  }

  Future<ForSureSaveResult> setActive(String? id) async {
    if (dirty || (id != null && _saved.find(id) == null)) {
      return ForSureSaveResult.unavailable;
    }
    return _write(
        ScenarioSet(activeId: id, scenarios: _saved.scenarios), _selectedId);
  }

  Future<ForSureSaveResult> delete() async {
    if (dirty || _selectedId == _saved.activeId || selected == null) {
      return ForSureSaveResult.unavailable;
    }
    return _write(
        ScenarioSet(activeId: _saved.activeId, scenarios: [
          for (final item in _saved.scenarios)
            if (item.id != _selectedId) item,
        ]),
        _saved.activeId);
  }

  Future<ForSureSaveResult> _write(
      ScenarioSet<T> next, String? selectedId) async {
    if (_saving) return ForSureSaveResult.unavailable;
    _saving = true;
    notifyListeners();
    final expected = _revision;
    var result = ForSureSaveResult.unavailable;
    try {
      result = await persist(next, expected);
    } on Exception {
      result = ForSureSaveResult.unavailable;
    } finally {
      if (!_disposed) {
        _saving = false;
        if (result == ForSureSaveResult.saved) {
          if (_revision == expected) _saved = next; // Local persistence.
          select(_saved.find(selectedId)?.id ??
              _saved.active?.id ??
              _saved.scenarios.firstOrNull?.id);
        } else {
          notifyListeners();
        }
      }
    }
    return result;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
