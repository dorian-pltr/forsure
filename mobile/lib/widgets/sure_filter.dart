import 'package:flutter/material.dart';

import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';
import 'sure_select_field.dart';

/// Compact trigger for a filter in a page or list header.
class SureFilter<T> extends StatelessWidget {
  const SureFilter({
    super.key,
    required this.title,
    required this.icon,
    this.label,
    this.selected = false,
    this.onSelected,
  })  : value = null,
        compact = false,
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
    this.compact = false,
    this.label,
    this.selected = false,
  })  : onSelected = null,
        useSheet = false;

  const SureFilter.sheet({
    super.key,
    required this.title,
    required this.icon,
    required this.value,
    required this.options,
    required this.onChanged,
    this.label,
  })  : selected = false,
        compact = false,
        onSelected = null,
        useSheet = true;

  final String title;
  final IconData icon;
  final String? label;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  final T? value;
  final Map<T, String>? options;
  final ValueChanged<T>? onChanged;
  final bool useSheet;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = SureColors.of(context).palette;
    final choices = options;
    final theme = Theme.of(context).textTheme;
    final labelStyle = compact ? theme.labelMedium : theme.labelLarge;
    final radius = BorderRadius.circular(SureTokens.radiusMd);
    final foreground = selected ? palette.textInverse : palette.textPrimary;
    Widget trigger(VoidCallback? onTap) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: 1,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: selected ? palette.buttonPrimary : palette.container,
                border: Border.all(
                  color:
                      selected ? Colors.transparent : palette.borderSecondary,
                ),
                borderRadius: radius,
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                    horizontal: compact ? SureSpacing.xs : SureSpacing.sm,
                    vertical: SureSpacing.xs),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: compact ? 13 : 15, color: foreground),
                    const SizedBox(width: SureSpacing.xs),
                    Flexible(
                      child: Text(
                        label ?? choices?[value] ?? title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: labelStyle?.copyWith(
                          color: foreground,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (choices != null)
                      Icon(Icons.expand_more,
                          size: compact ? 13 : 15, color: foreground),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (choices == null) {
      return Semantics(
        label: label == null ? null : title,
        selected: selected,
        button: true,
        child:
            trigger(onSelected == null ? null : () => onSelected!(!selected)),
      );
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
          button: true,
          child: trigger(open),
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
      padding: EdgeInsets.zero,
      itemBuilder: (_) => [
        for (final option in choices.entries)
          CheckedPopupMenuItem(
            value: option.key,
            checked: option.key == value,
            child: Text(option.value),
          ),
      ],
      child: IgnorePointer(child: trigger(null)),
    );
  }
}
