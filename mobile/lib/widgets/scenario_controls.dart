import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/forsure_state_sync.dart';
import '../services/scenario_editor.dart';
import 'forsure_save_feedback.dart';
import 'sure_filter.dart';

Future<bool> confirmScenarioDiscard(BuildContext context) async {
  final l = AppLocalizations.of(context);
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l.scenarioDiscardTitle),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l.commonCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l.scenarioDiscard),
            ),
          ],
        ),
      ) ??
      false;
}

class ScenarioPopGuard<T> extends StatelessWidget {
  const ScenarioPopGuard(
      {super.key, required this.editor, required this.child});

  final ScenarioEditor<T> editor;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope<void>(
        canPop: !editor.dirty && !editor.saving,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop || editor.saving || !editor.dirty) return;
          if (!await confirmScenarioDiscard(context) || !context.mounted) {
            return;
          }
          editor.select(editor.selected?.id);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) Navigator.of(context).pop();
          });
        },
        child: child,
      );
}

class ScenarioControls<T> extends StatelessWidget {
  const ScenarioControls({
    super.key,
    required this.editor,
    this.valid = true,
    this.footer,
  });

  final ScenarioEditor<T> editor;
  final bool valid;
  final Widget? footer;

  Future<void> _run(
      BuildContext context, Future<ForSureSaveResult> work) async {
    final result = await work;
    if (!context.mounted) return;
    if (result != ForSureSaveResult.saved) {
      showForSureSaveFailure(context, result);
    }
  }

  Future<void> _saveAs(BuildContext context) async {
    final l = AppLocalizations.of(context);
    var name = '';
    final chosen = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.projectionsSaveScenarioTitle),
        content: TextFormField(
          autofocus: true,
          maxLength: 64,
          onChanged: (value) => name = value.trim(),
          onFieldSubmitted: (value) => Navigator.pop(context, value.trim()),
          decoration:
              InputDecoration(labelText: l.projectionsScenarioNameLabel),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, name),
            child: Text(l.commonSave),
          ),
        ],
      ),
    );
    if (chosen == null || chosen.isEmpty || !context.mounted) return;
    await _run(context, editor.save(newName: chosen));
  }

  Future<void> _delete(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.scenarioDeleteTitle),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.commonDelete),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await _run(context, editor.delete());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final current = editor.selected;
    final active = current != null && current.id == editor.saved.activeId;
    final canCopy =
        valid && !editor.saving && editor.saved.scenarios.length < 25;
    final canSave = valid &&
        !editor.saving &&
        (current == null ? canCopy : editor.dirty && !editor.changedElsewhere);
    final list = {
      for (final item in editor.saved.scenarios)
        item.id:
            item.name.trim().isEmpty ? l.projectionsScenarioBase : item.name,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (list.isNotEmpty || canCopy || editor.dirty)
          Row(
            children: [
              if (list.isNotEmpty)
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: SureFilter<String>.menu(
                      icon: active
                          ? Icons.check_circle_outline
                          : Icons.layers_outlined,
                      title: l.scenarioSelector,
                      label: list[current?.id ?? list.keys.first],
                      value: current?.id ?? list.keys.first,
                      options: {
                        for (final entry in list.entries)
                          entry.key: entry.key == editor.saved.activeId
                              ? '${entry.value} · ${l.scenarioActive}'
                              : entry.value,
                      },
                      onChanged: editor.saving
                          ? null
                          : (id) async {
                              if (id == current?.id) return;
                              if (editor.dirty &&
                                  !await confirmScenarioDiscard(context)) {
                                return;
                              }
                              if (context.mounted) editor.select(id);
                            },
                    ),
                  ),
                ),
              if (list.isEmpty) const Spacer(),
              if (current != null || editor.dirty || canCopy)
                PopupMenuButton<String>(
                  tooltip: l.scenarioActions,
                  enabled: !editor.saving,
                  onSelected: (action) async {
                    switch (action) {
                      case 'copy':
                        await _saveAs(context);
                      case 'activate':
                        await _run(context, editor.setActive(current?.id));
                      case 'deactivate':
                        await _run(context, editor.setActive(null));
                      case 'discard':
                        if (await confirmScenarioDiscard(context) &&
                            context.mounted) {
                          editor.select(current?.id);
                        }
                      case 'delete':
                        await _delete(context);
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                        value: 'copy',
                        enabled: canCopy,
                        child: Text(current == null
                            ? l.projectionsSaveScenarioTitle
                            : l.scenarioSaveCopy)),
                    if (current != null && !active)
                      PopupMenuItem(
                          value: 'activate',
                          enabled: !editor.dirty,
                          child: Text(l.scenarioMakeActive)),
                    if (active)
                      PopupMenuItem(
                          value: 'deactivate',
                          enabled: !editor.dirty,
                          child: Text(l.scenarioDeactivate)),
                    if (editor.dirty)
                      PopupMenuItem(
                          value: 'discard', child: Text(l.scenarioDiscard)),
                    if (current != null && !active)
                      PopupMenuItem(
                          value: 'delete',
                          enabled: !editor.dirty,
                          child: Text(l.commonDelete)),
                  ],
                ),
            ],
          ),
        if (editor.dirty || editor.saving)
          Row(
            children: [
              Expanded(
                child: Text(l.scenarioDraft,
                    style: Theme.of(context).textTheme.labelMedium),
              ),
              FilledButton(
                onPressed: canSave
                    ? () => current == null
                        ? _saveAs(context)
                        : _run(context, editor.save())
                    : null,
                child: Text(l.commonSave),
              ),
            ],
          ),
        if (editor.changedElsewhere)
          Text(l.scenarioConflictHint,
              style: Theme.of(context).textTheme.bodySmall),
        if (footer != null) footer!,
      ],
    );
  }
}
