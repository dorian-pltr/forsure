import 'package:flutter/material.dart';

import '../theme/sure_colors.dart';
import 'sure_chip.dart';

/// App-wide filter pill. Every filter has an accessible title and an icon.
class SureFilter<T> extends StatelessWidget {
  const SureFilter({
    super.key,
    required this.title,
    required this.icon,
    this.label,
    this.selected = false,
    this.onSelected,
  })  : value = null,
        options = null,
        onChanged = null;

  const SureFilter.menu({
    super.key,
    required this.title,
    required this.icon,
    required this.value,
    required this.options,
    required this.onChanged,
  })  : label = null,
        selected = false,
        onSelected = null;

  final String title;
  final IconData icon;
  final String? label;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  final T? value;
  final Map<T, String>? options;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = SureColors.of(context).palette;
    final choices = options;
    final chip = SureChip(
      label: choices?[value] ?? label ?? title,
      selected: selected,
      leading: Icon(icon,
          size: 16,
          color: selected ? palette.textInverse : palette.textSecondary),
      onSelected: onSelected,
    );
    if (choices == null) {
      return Semantics(label: label == null ? null : title, child: chip);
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
      child: IgnorePointer(child: chip),
    );
  }
}
