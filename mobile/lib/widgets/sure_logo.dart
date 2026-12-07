import 'package:flutter/material.dart';

/// Displays the same For Sure artwork as the launcher in each theme.
class SureLogo extends StatelessWidget {
  const SureLogo({super.key, this.size = 36});

  /// Square edge length in logical pixels.
  final double size;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pixelSize = (size * MediaQuery.devicePixelRatioOf(context)).ceil();
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.22),
      child: Image.asset(
        isDark ? 'assets/icon/app_icon_dark.png' : 'assets/icon/app_icon.png',
        width: size,
        height: size,
        cacheWidth: pixelSize,
        semanticLabel: 'For Sure',
      ),
    );
  }
}
