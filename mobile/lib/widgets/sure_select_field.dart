import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class SureOption<T> {
  const SureOption({required this.value, required this.label});
  final T value;
  final String label;
}

/// One selection field across the app. A UIKit list on iOS supports Dynamic
/// Type, VoiceOver and swipe dismissal. The Flutter route also works on web.
class SureSelectField<T> extends StatefulWidget {
  const SureSelectField(
      {super.key,
      required this.value,
      required this.items,
      required this.decoration,
      this.trigger,
      required this.onChanged});
  final T value;
  final List<SureOption<T>> items;
  final InputDecoration decoration;
  final Widget Function(VoidCallback?)? trigger;
  final ValueChanged<T>? onChanged;

  @override
  State<SureSelectField<T>> createState() => _SureSelectFieldState<T>();
}

class _SureSelectFieldState<T> extends State<SureSelectField<T>> {
  static const _channel = MethodChannel('am.sure.mobile/selection');
  bool _open = false;
  Future<void> _select() async {
    if (_open || widget.onChanged == null || widget.items.isEmpty) return;
    _open = true;
    final options = List<SureOption<T>>.of(widget.items);
    final selected = options.indexWhere((o) => o.value == widget.value);
    final title = widget.decoration.labelText ?? '';
    try {
      int? index;
      var presented = false;
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        try {
          index = await _channel.invokeMethod<int>('choose', {
            'title': title,
            'labels': [for (final o in options) o.label],
            'selected': selected,
            'dark': Theme.of(context).brightness == Brightness.dark,
            'cancel': MaterialLocalizations.of(context).cancelButtonLabel
          });
          presented = true;
        } on MissingPluginException {
          // The Flutter route is also used on hosts without the UIKit bridge.
        } on PlatformException {
          // The native presenter may be transitioning between routes.
        }
      }
      if (!presented && mounted) {
        index = await showModalBottomSheet<int>(
            context: context,
            useSafeArea: true,
            builder: (context) => SafeArea(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (title.isNotEmpty)
                    Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(title,
                            style: Theme.of(context).textTheme.titleMedium)),
                  Flexible(
                      child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: options.length,
                          itemBuilder: (context, i) => ListTile(
                              title: Text(options[i].label),
                              selected: i == selected,
                              trailing: i == selected
                                  ? const Icon(Icons.check)
                                  : null,
                              onTap: () => Navigator.pop(context, i))))
                ])));
      }
      if (!mounted || index == null || index < 0 || index >= options.length) {
        return;
      }
      final value = options[index].value;
      if (widget.items.any((o) => o.value == value)) {
        widget.onChanged?.call(value);
      }
    } finally {
      _open = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final current =
        widget.items.where((o) => o.value == widget.value).firstOrNull;
    final enabled = widget.onChanged != null && widget.items.isNotEmpty;
    final trigger = widget.trigger;
    if (trigger != null) return trigger(enabled ? _select : null);
    return Semantics(
        button: true,
        enabled: enabled,
        child: InkWell(
            onTap: enabled ? _select : null,
            borderRadius: BorderRadius.circular(12),
            child: InputDecorator(
                isEmpty: current == null,
                decoration: widget.decoration.copyWith(
                    enabled: enabled,
                    suffixIcon: const Icon(Icons.expand_more)),
                child: Text(current?.label ?? '',
                    maxLines: 1, overflow: TextOverflow.ellipsis))));
  }
}
