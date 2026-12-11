import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/category.dart' as models;
import '../theme/sure_spacing.dart';
import 'sure_filter.dart';

class CategoryFilter extends StatelessWidget {
  final List<models.Category> availableCategories;
  final Set<String> selectedCategoryIds;
  final ValueChanged<Set<String>> onSelectionChanged;

  const CategoryFilter({
    super.key,
    required this.availableCategories,
    required this.selectedCategoryIds,
    required this.onSelectionChanged,
  });

  Future<void> _selectCategories(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final selected = Set<String>.of(selectedCategoryIds);
    final result = await showModalBottomSheet<Set<String>>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: SureSpacing.xl),
                child: Row(children: [
                  Expanded(
                      child: Text(
                    l.filterCategory,
                    style: Theme.of(context).textTheme.titleLarge,
                  )),
                  TextButton(
                    onPressed: () => Navigator.pop(context, selected),
                    child:
                        Text(MaterialLocalizations.of(context).okButtonLabel),
                  ),
                ]),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    ListTile(
                      title: Text(l.commonAll),
                      selected: selected.isEmpty,
                      trailing:
                          selected.isEmpty ? const Icon(Icons.check) : null,
                      onTap: () => update(selected.clear),
                    ),
                    for (final category in availableCategories)
                      CheckboxListTile(
                        title: Text(category.displayName),
                        value: selected.contains(category.id),
                        onChanged: (include) => update(() {
                          if (include == true) {
                            selected.add(category.id);
                          } else {
                            selected.remove(category.id);
                          }
                        }),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted || result == null) return;
    onSelectionChanged(
        result.length == availableCategories.length ? {} : result);
  }

  @override
  Widget build(BuildContext context) {
    if (availableCategories.isEmpty) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final count = selectedCategoryIds.length;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: SureSpacing.xl),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: SureFilter<void>(
          title: l.filterCategory,
          icon: Icons.label_outline,
          label: count == 0 ? null : '${l.filterCategory} · $count',
          selected: count > 0,
          onSelected: (_) => _selectCategories(context),
        ),
      ),
    );
  }
}
