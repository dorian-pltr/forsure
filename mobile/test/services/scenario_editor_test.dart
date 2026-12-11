import 'package:flutter_test/flutter_test.dart';
import 'package:sure_mobile/models/scenario_set.dart';
import 'package:sure_mobile/services/forsure_state_sync.dart';
import 'package:sure_mobile/services/scenario_editor.dart';

void main() {
  test(
      'drafts stay local, copies preserve the active scenario, and conflicts keep input',
      () async {
    const baseline = SavedScenario('baseline', 'Base', 10);
    final writes = <(ScenarioSet<int>, int)>[];
    var outcome = ForSureSaveResult.saved;
    final editor = ScenarioEditor<int>(
      initial: () => 0,
      persist: (value, version) async {
        writes.add((value, version));
        return outcome;
      },
    );
    addTearDown(editor.dispose);
    editor.receive(
        const ScenarioSet(activeId: 'baseline', scenarios: [baseline]), 3);
    editor.edit(11);
    expect(writes, isEmpty);
    expect(editor.saved.active?.inputs, 10);
    expect(await editor.save(newName: 'Variante'), ForSureSaveResult.saved);
    expect(writes.single.$2, 3);
    expect(editor.saved.active?.id, 'baseline');
    final copy = editor.selected!;
    expect(copy.inputs, 11);
    expect(await editor.setActive(copy.id), ForSureSaveResult.saved);
    expect(editor.saved.active?.id, copy.id);
    editor.edit(12);
    outcome = ForSureSaveResult.unavailable;
    expect(await editor.save(), ForSureSaveResult.unavailable);
    expect(editor.dirty, isTrue);
    expect(editor.inputs, 12);
    editor.receive(
        ScenarioSet(activeId: 'baseline', scenarios: [baseline, copy]), 4);
    expect(await editor.save(), ForSureSaveResult.conflict);
    expect(writes.length, 3);
    expect(editor.inputs, 12);
    editor.select('baseline');
    expect(editor.dirty, isFalse);
    expect(editor.inputs, 10);
  });
}
