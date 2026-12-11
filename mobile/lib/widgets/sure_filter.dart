import 'package:flutter/material.dart';

import '../theme/sure_colors.dart';
import 'sure_chip.dart';
import 'sure_select_field.dart';

/// App-wide filter pill. Every filter has an accessible title and an icon.
class SureFilter<T> extends StatelessWidget {
  const SureFilter({
    super.key,
    required this.title,
    required this.icon,
    this.label,
    this.selected = false,
    this.onSelected,
    this.onLongPress,
    this.details,
    this.compact = false,
  })  : value = null,
        options = null,
        onChanged = null,
        useSheet = false;

  const SureFilter.menu({
    super.key,
    required this.title,
    required this.icon,
    required this.value,
    required this.options,
    required this.onChanged,
    this.label,
    this.selected = false,
    this.compact = false,
  })  : onSelected = null,
        onLongPress = null,
        details = null,
        useSheet = false;

  const SureFilter.sheet({
    super.key,
    required this.title,
    required this.icon,
    required this.value,
    required this.options,
    required this.onChanged,
  })  : label = null,
        selected = false,
        onSelected = null,
        onLongPress = null,
        details = null,
        compact = false,
        useSheet = true;

  final String title;
  final IconData icon;
  final String? label;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  final T? value;
  final Map<T, String>? options;
  final ValueChanged<T>? onChanged;
  final VoidCallback? onLongPress;
  final Widget? details;
  final bool compact;
  final bool useSheet;

  @override
  Widget build(BuildContext context) {
    final palette = SureColors.of(context).palette;
    final choices = options;
    Widget chip(ValueChanged<bool>? select) => SureChip(
          label: choices?[value] ?? label ?? title,
          selected: selected,
          leading: Icon(icon,
              size: compact ? 14 : 16,
              color: selected ? palette.textInverse : palette.textSecondary),
          compact: compact,
          details: details == null
              ? null
              : DefaultTextStyle.merge(
                  style: TextStyle(
                      color:
                          selected ? palette.textInverse : palette.textPrimary),
                  child: details!,
                ),
          onSelected: select,
          onLongPress: onLongPress,
        );
    if (choices == null) {
      return Semantics(
          label: label == null ? null : title, child: chip(onSelected));
    }
    if (useSheet) {
      return SureSelectField<T?>(
        value: value,
        decoration: InputDecoration(labelText: title),
        items: [
          for (final option in choices.entries)
            SureOption(value: option.key, label: option.value),
        ],
        trigger: (open) => Semantics(
          label: title,
          child: chip(open == null ? null : (_) => open()),
        ),
        onChanged: onChanged == null
            ? null
            : (next) {
                if (next != null) onChanged!(next);
              },
      );
    }
    return PopupMenuButton<T>(
      tooltip: title,
      initialValue: value,
      enabled: onChanged != null,
      onSelected: onChanged,
      itemBuilder: (_) => [
        for (final option in choices.entries)
          CheckedPopupMenuItem(
            value: option.key,
            checked: option.key == value,
            child: Text(option.value),
          ),
      ],
      child: IgnorePointer(child: chip(null)),
    );
  }
}
