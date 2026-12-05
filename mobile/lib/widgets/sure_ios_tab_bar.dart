import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Uses the system tab bar when the iOS host supplies one. Flutter keeps
/// ownership of route selection, including changes initiated inside screens.
class SureIosTabBar extends StatefulWidget {
  const SureIosTabBar(
      {super.key,
      required this.symbols,
      required this.labels,
      required this.selected,
      required this.onChanged,
      required this.onFloatingChanged,
      required this.fallback});
  final List<String> symbols, labels;
  final int selected;
  final ValueChanged<int> onChanged;
  final ValueChanged<bool> onFloatingChanged;
  final Widget fallback;

  @override
  State<SureIosTabBar> createState() => _SureIosTabBarState();
}

class _SureIosTabBarState extends State<SureIosTabBar> {
  static const host = MethodChannel('am.sure.mobile/selection');
  MethodChannel? bar;
  bool available = false;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) _checkHost();
  }

  Future<void> _checkHost() async {
    try {
      final presentation = await host.invokeMethod<String>('tabPresentation');
      if (presentation == null || !mounted) return;
      setState(() => available = true);
      widget.onFloatingChanged(presentation == 'floating');
    } on MissingPluginException {
      // Flutter-only hosts retain the shared navigation destinations.
    } on PlatformException {
      // The native host may not have finished starting.
    }
  }

  Map<String, Object> get configuration => {
        'labels': widget.labels,
        'symbols': widget.symbols,
        'selected': widget.selected,
        'dark': Theme.of(context).brightness == Brightness.dark
      };

  @override
  void dispose() {
    bar?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!available) return widget.fallback;
    final current = configuration;
    return SafeArea(
        top: false,
        bottom: false,
        child: SizedBox(
            height: 60 + MediaQuery.paddingOf(context).bottom,
            child: UiKitView(
                viewType: 'am.sure.mobile/tabs',
                gestureRecognizers: {
                  Factory<OneSequenceGestureRecognizer>(
                      EagerGestureRecognizer.new)
                },
                creationParams: current,
                creationParamsCodec: const StandardMessageCodec(),
                onPlatformViewCreated: (id) {
                  if (!mounted) return;
                  final channel = MethodChannel('am.sure.mobile/tabs/$id');
                  bar = channel;
                  channel.setMethodCallHandler((call) async {
                    final index = call.arguments;
                    if (mounted &&
                        call.method == 'select' &&
                        index is int &&
                        index >= 0 &&
                        index < widget.labels.length) {
                      widget.onChanged(index);
                    }
                  });
                  channel.invokeMethod<void>('update', configuration);
                })));
  }

  @override
  void didUpdateWidget(covariant SureIosTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected != oldWidget.selected ||
        !listEquals(widget.labels, oldWidget.labels) ||
        !listEquals(widget.symbols, oldWidget.symbols)) {
      _sync();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  void _sync() {
    if (bar == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) bar?.invokeMethod<void>('update', configuration);
    });
  }
}
