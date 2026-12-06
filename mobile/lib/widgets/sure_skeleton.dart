import 'package:flutter/material.dart';

import '../theme/sure_colors.dart';

/// NuxtUI-inspired skeleton placeholder with a smooth iOS-style shimmer wave.
///
/// Use directly as a sized box (`SureSkeleton.box(...)`) or as a wrapper
/// (`SureSkeleton(isLoading: ..., child: ...)`) around any data widget so
/// stable labels stay anchored while refreshing values shimmer in place.
class SureSkeleton extends StatefulWidget {
  const SureSkeleton({
    super.key,
    required this.isLoading,
    required this.child,
    this.width,
    this.height = 16,
    this.borderRadius = 6,
  });

  const SureSkeleton.box({
    super.key,
    required double this.width,
    required this.height,
    this.borderRadius = 6,
  })  : isLoading = true,
        child = null;

  final bool isLoading;
  final Widget? child;
  final double? width;
  final double height;
  final double borderRadius;

  @override
  State<SureSkeleton> createState() => _SureSkeletonState();
}

class _SureSkeletonState extends State<SureSkeleton>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  void _syncAnimation() {
    if (widget.isLoading) {
      _controller ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1350),
      )..repeat();
    } else {
      _controller?.dispose();
      _controller = null;
    }
  }

  @override
  void initState() {
    super.initState();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant SureSkeleton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isLoading != widget.isLoading) {
      _syncAnimation();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isLoading) {
      return widget.child ?? const SizedBox.shrink();
    }

    final palette = SureColors.of(context).palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = palette.textPrimary.withValues(alpha: isDark ? 0.10 : 0.08);
    final highlightColor =
        palette.textPrimary.withValues(alpha: isDark ? 0.24 : 0.18);
    final controller = _controller!;

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final slide = -1.0 + 3.0 * controller.value;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            gradient: LinearGradient(
              begin: Alignment(slide - 0.8, -0.2),
              end: Alignment(slide + 0.8, 0.2),
              colors: [baseColor, highlightColor, baseColor],
              stops: const [0.1, 0.5, 0.9],
            ),
          ),
        );
      },
    );
  }
}
