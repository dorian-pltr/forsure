import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/fee_analysis.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import 'money_text.dart';

// The summary owns rate readouts; the legend only needs the curve names.
String _labelWithoutRate(String label) =>
    label.replaceFirst(RegExp(r'\s*\([^()]*\)$'), '');

/// Interactive dual-curve chart comparing wealth growth at current fees vs
/// optimized target fees, shading the compounded fee drag gap.
class FeeDragChart extends StatefulWidget {
  const FeeDragChart({
    super.key,
    required this.points,
    required this.formatMoney,
    required this.currentLabel,
    required this.targetLabel,
    required this.dragLabel,
    this.hidden = false,
  });

  final List<FeeDragPoint> points;
  final String Function(double) formatMoney;
  final String currentLabel;
  final String targetLabel;
  final String dragLabel;
  final bool hidden;

  @override
  State<FeeDragChart> createState() => _FeeDragChartState();
}

class _FeeDragChartState extends State<FeeDragChart> {
  int? _selectedIndex;

  void _updateSelection(double dx, double width) {
    if (widget.points.length <= 1 || width <= 0) return;
    final ratio = (dx / width).clamp(0.0, 1.0);
    final idx = (ratio * (widget.points.length - 1)).round();
    if (_selectedIndex != idx) setState(() => _selectedIndex = idx);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.points.isEmpty) return const SizedBox.shrink();
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context).textTheme;
    final selectedIndex = _selectedIndex?.clamp(0, widget.points.length - 1);
    final active = selectedIndex == null ? null : widget.points[selectedIndex];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              active == null ? widget.dragLabel : '${active.calendarYear}',
              style: theme.labelLarge?.copyWith(color: palette.textSecondary),
            ),
            if (active != null)
              Text(
                widget.hidden
                    ? '••••'
                    : '${widget.dragLabel}: ${widget.formatMoney(active.cumulativeLoss)}',
                style: SureMoney.tabular(
                  theme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: active.cumulativeLoss > 0
                        ? palette.destructive
                        : palette.success,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: SureSpacing.xs),
        Wrap(
          spacing: SureSpacing.md,
          runSpacing: SureSpacing.xs,
          children: [
            _LegendDot(
              color: palette.success,
              label: _labelWithoutRate(widget.targetLabel),
              value: active == null
                  ? null
                  : widget.hidden
                      ? '•••'
                      : widget.formatMoney(active.targetFeeValue),
            ),
            _LegendDot(
              color: palette.info,
              label: _labelWithoutRate(widget.currentLabel),
              value: active == null
                  ? null
                  : widget.hidden
                      ? '•••'
                      : widget.formatMoney(active.currentFeeValue),
            ),
          ],
        ),
        const SizedBox(height: SureSpacing.md),
        if (widget.hidden)
          SizedBox(
            height: 164,
            child: Center(
              child: Text(
                '••••',
                style:
                    theme.headlineMedium?.copyWith(color: palette.textSubdued),
              ),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => _updateSelection(d.localPosition.dx, width),
                onHorizontalDragStart: (d) =>
                    _updateSelection(d.localPosition.dx, width),
                onHorizontalDragUpdate: (d) =>
                    _updateSelection(d.localPosition.dx, width),
                onHorizontalDragEnd: (_) =>
                    setState(() => _selectedIndex = null),
                child: SizedBox(
                  height: 176,
                  width: width,
                  child: CustomPaint(
                    painter: _FeeDragPainter(
                      points: widget.points,
                      selectedIndex: _selectedIndex,
                      targetColor: palette.success,
                      currentColor: palette.info,
                      dragColor: palette.destructive,
                      gridColor: palette.borderSecondary,
                      markerColor: palette.textPrimary,
                    ),
                  ),
                ),
              );
            },
          ),
        const SizedBox(height: SureSpacing.xs),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${widget.points.first.calendarYear}',
              style: theme.labelSmall?.copyWith(color: palette.textSecondary),
            ),
            Text(
              '${widget.points.last.calendarYear}',
              style: theme.labelSmall?.copyWith(color: palette.textSecondary),
            ),
          ],
        ),
      ],
    );
  }
}

class _FeeDragPainter extends CustomPainter {
  const _FeeDragPainter({
    required this.points,
    required this.selectedIndex,
    required this.targetColor,
    required this.currentColor,
    required this.dragColor,
    required this.gridColor,
    required this.markerColor,
  });

  final List<FeeDragPoint> points;
  final int? selectedIndex;
  final Color targetColor;
  final Color currentColor;
  final Color dragColor;
  final Color gridColor;
  final Color markerColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    const topPad = 10.0;
    const bottomPad = 6.0;
    final plotHeight = math.max(1.0, size.height - topPad - bottomPad);

    var maxValue = 0.0;
    for (final p in points) {
      maxValue = math.max(maxValue, p.targetFeeValue);
      maxValue = math.max(maxValue, p.currentFeeValue);
    }
    if (maxValue <= 0) maxValue = 1.0;

    double xAt(int i) => (i / (points.length - 1)) * size.width;
    double yAt(double v) =>
        topPad + plotHeight - (v.clamp(0.0, maxValue) / maxValue) * plotHeight;

    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.6)
      ..strokeWidth = 1;
    for (final f in const [0.0, 0.33, 0.66, 1.0]) {
      final y = topPad + plotHeight * f;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Shaded fee drag area between target and current curves
    final gapPath = Path()..moveTo(xAt(0), yAt(points.first.targetFeeValue));
    for (var i = 1; i < points.length; i++) {
      gapPath.lineTo(xAt(i), yAt(points[i].targetFeeValue));
    }
    for (var i = points.length - 1; i >= 0; i--) {
      gapPath.lineTo(xAt(i), yAt(points[i].currentFeeValue));
    }
    gapPath.close();
    canvas.drawPath(
      gapPath,
      Paint()..color = dragColor.withValues(alpha: 0.22),
    );

    void drawLine(double Function(FeeDragPoint) val, Color color, double width) {
      final path = Path()..moveTo(xAt(0), yAt(val(points.first)));
      for (var i = 1; i < points.length; i++) {
        path.lineTo(xAt(i), yAt(val(points[i])));
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    drawLine((p) => p.targetFeeValue, targetColor, 2.2);
    drawLine((p) => p.currentFeeValue, currentColor, 2.2);

    if (selectedIndex != null &&
        selectedIndex! >= 0 &&
        selectedIndex! < points.length) {
      final sx = xAt(selectedIndex!);
      canvas.drawLine(
        Offset(sx, topPad),
        Offset(sx, size.height - bottomPad),
        Paint()
          ..color = markerColor.withValues(alpha: 0.45)
          ..strokeWidth = 1.2,
      );
      canvas.drawCircle(
        Offset(sx, yAt(points[selectedIndex!].targetFeeValue)),
        4,
        Paint()..color = targetColor,
      );
      canvas.drawCircle(
        Offset(sx, yAt(points[selectedIndex!].currentFeeValue)),
        4,
        Paint()..color = currentColor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FeeDragPainter old) =>
      old.points != points || old.selectedIndex != selectedIndex;
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.label,
    required this.value,
  });

  final Color color;
  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context).textTheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          value == null ? label : '$label: ',
          style: theme.labelSmall?.copyWith(color: palette.textSecondary),
        ),
        if (value != null)
          Text(
            value!,
            style: SureMoney.tabular(
              theme.labelSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
      ],
    );
  }
}
