import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/sure_colors.dart';

/// One slice of a [CashFlowDonutChart].
class DonutSegment {
  const DonutSegment({required this.value, required this.color});

  /// Nonnegative magnitude; slices are drawn proportionally.
  final double value;
  final Color color;
}

/// Lightweight donut chart (a [CustomPainter], no charting dependency) used by
/// the cash flow screen, mirroring the web dashboard's outflows donut: one
/// slice per category with a small gap between slices and an arbitrary
/// [center] widget (typically the side total).
///
/// With [hidden] (privacy mode) only the empty track is drawn: the slice
/// proportions would give the masked amounts away.
class CashFlowDonutChart extends StatelessWidget {
  const CashFlowDonutChart({
    super.key,
    required this.segments,
    this.center,
    this.size = 200,
    this.strokeWidth = 18,
    this.semanticLabel,
    this.hidden = false,
    this.selectedIndex,
    this.onSelected,
    this.onSegmentTap,
  });

  final List<DonutSegment> segments;
  final Widget? center;
  final double size;
  final double strokeWidth;
  final String? semanticLabel;
  final bool hidden;
  final int? selectedIndex;
  final ValueChanged<int?>? onSelected;
  final ValueChanged<int>? onSegmentTap;

  int? _segmentAt(Offset position, double diameter) {
    final delta = position - Offset(diameter / 2, diameter / 2);
    if (delta.distance < diameter / 2 - strokeWidth - 5 ||
        delta.distance > diameter / 2) {
      return null;
    }
    final turn = (math.atan2(delta.dy, delta.dx) + math.pi / 2) % (2 * math.pi);
    final total =
        segments.fold<double>(0, (sum, s) => sum + math.max(0, s.value));
    var end = 0.0;
    for (var i = 0; total > 0 && i < segments.length; i++) {
      final start = end;
      end += math.max(0, segments[i].value) / total * 2 * math.pi;
      final gap = segments.where((s) => s.value > 0).length > 1
          ? _DonutPainter._gap / 2
          : 0;
      if (turn >= start + gap && turn <= end - gap) {
        return i;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final palette = SureColors.of(context).palette;
    final chart = Semantics(
      label: semanticLabel,
      image: true,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _DonutPainter(
            segments: hidden ? const [] : segments,
            strokeWidth: strokeWidth,
            trackColor: palette.surfaceInset,
            selected: hidden ? null : selectedIndex,
          ),
          child: center == null
              ? null
              : Center(
                  child: Padding(
                    padding: EdgeInsets.all(strokeWidth + 8),
                    child: center,
                  ),
                ),
        ),
      ),
    );
    if (hidden || (onSelected == null && onSegmentTap == null)) return chart;
    return SizedBox.square(
        dimension: size,
        child: LayoutBuilder(builder: (context, box) {
          void select(Offset p) =>
              onSelected?.call(_segmentAt(p, box.maxWidth));
          return MouseRegion(
              cursor: SystemMouseCursors.click,
              onHover:
                  onSelected == null ? null : (e) => select(e.localPosition),
              onExit: onSelected == null ? null : (_) => onSelected!(null),
              child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: onSelected == null
                      ? null
                      : (e) => select(e.localPosition),
                  onHorizontalDragUpdate: onSelected == null
                      ? null
                      : (e) => select(e.localPosition),
                  onTapUp: onSegmentTap == null
                      ? null
                      : (e) {
                          final index =
                              _segmentAt(e.localPosition, box.maxWidth);
                          if (index != null) onSegmentTap!(index);
                        },
                  child: chart));
        }));
  }

  /// Parses a `#rrggbb` (or `#aarrggbb`) category color; returns [fallback]
  /// when [hex] is missing or malformed.
  static Color colorFromHex(String? hex, Color fallback) {
    if (hex == null) return fallback;
    var value = hex.trim().replaceFirst('#', '');
    if (value.length == 6) value = 'FF$value';
    if (value.length != 8) return fallback;
    final parsed = int.tryParse(value, radix: 16);
    return parsed == null ? fallback : Color(parsed);
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({
    required this.segments,
    required this.strokeWidth,
    required this.trackColor,
    required this.selected,
  });

  final List<DonutSegment> segments;
  final double strokeWidth;
  final Color trackColor;
  final int? selected;

  // Gap between slices, in radians (~1.5°), like the web donut's padAngle.
  static const double _gap = 0.026;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: (math.min(size.width, size.height) - strokeWidth) / 2,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    final total =
        segments.fold<double>(0, (sum, s) => sum + math.max(0, s.value));
    if (total <= 0) {
      canvas.drawArc(rect, 0, math.pi * 2, false, paint..color = trackColor);
      return;
    }

    final visible = segments.where((s) => s.value > 0).toList();
    final gap = visible.length > 1 ? _gap : 0.0;
    var start = -math.pi / 2;
    for (final segment in visible) {
      final sweep = segment.value / total * math.pi * 2;
      final drawn = math.max(0.0, sweep - gap);
      if (drawn > 0) {
        final isSelected = selected == null ||
            (selected! >= 0 &&
                selected! < segments.length &&
                identical(segments[selected!], segment));
        canvas.drawArc(
            rect,
            start + gap / 2,
            drawn,
            false,
            paint
              ..color = isSelected
                  ? segment.color
                  : segment.color.withValues(alpha: .28));
      }
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) {
    if (oldDelegate.selected != selected ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.segments.length != segments.length) {
      return true;
    }
    for (var i = 0; i < segments.length; i++) {
      if (oldDelegate.segments[i].value != segments[i].value ||
          oldDelegate.segments[i].color != segments[i].color) {
        return true;
      }
    }
    return false;
  }
}
