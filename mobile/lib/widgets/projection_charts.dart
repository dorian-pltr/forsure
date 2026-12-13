import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/wealth_projection.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import 'money_text.dart';

/// Interactive stacked area chart breaking down projected wealth into
/// starting capital, cumulative contributions, and compound gains.
class CompoundGrowthChart extends StatefulWidget {
  const CompoundGrowthChart({
    super.key,
    required this.points,
    required this.formatMoney,
    required this.principalLabel,
    required this.contributionsLabel,
    required this.gainsLabel,
    required this.totalLabel,
    this.fireTarget,
    this.fireLabel,
    this.inflectionYearOffset,
    this.hidden = false,
  });

  final List<ProjectionYearPoint> points;
  final String Function(double) formatMoney;
  final String principalLabel;
  final String contributionsLabel;
  final String gainsLabel;
  final String totalLabel;
  final double? fireTarget;
  final String? fireLabel;
  final int? inflectionYearOffset;
  final bool hidden;

  @override
  State<CompoundGrowthChart> createState() => _CompoundGrowthChartState();
}

class _CompoundGrowthChartState extends State<CompoundGrowthChart> {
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
    final selectedIndex = _selectedIndex;
    final index = (selectedIndex ?? widget.points.length - 1)
        .clamp(0, widget.points.length - 1);
    final active = widget.points[index];

    final principalColor = palette.textSubdued;
    final contribColor = palette.info;
    final gainColor = active.gainsPart >= 0 ? palette.success : palette.destructive;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (selectedIndex != null) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${active.calendarYear}',
                style: theme.labelLarge?.copyWith(color: palette.textSecondary),
              ),
              Text(
                widget.hidden ? '••••' : widget.formatMoney(active.totalValue),
                style: SureMoney.tabular(
                  theme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: SureSpacing.xs),
        ],
        Wrap(
          spacing: SureSpacing.md,
          runSpacing: SureSpacing.xs,
          children: [
            _LegendValue(
              color: principalColor,
              label: widget.principalLabel,
              value: selectedIndex == null
                  ? null
                  : widget.hidden
                      ? '•••'
                      : widget.formatMoney(active.initialCapitalPart),
            ),
            _LegendValue(
              color: contribColor,
              label: widget.contributionsLabel,
              value: selectedIndex == null
                  ? null
                  : widget.hidden
                      ? '•••'
                      : widget.formatMoney(active.contributionsPart),
            ),
            _LegendValue(
              color: gainColor,
              label: widget.gainsLabel,
              value: selectedIndex == null
                  ? null
                  : widget.hidden
                      ? '•••'
                      : widget.formatMoney(active.gainsPart),
            ),
          ],
        ),
        const SizedBox(height: SureSpacing.md),
        if (widget.hidden)
          SizedBox(
            height: 170,
            child: Center(
              child: Text(
                '••••',
                style: theme.headlineMedium?.copyWith(color: palette.textSubdued),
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
                onHorizontalDragEnd: (_) => setState(() => _selectedIndex = null),
                onTapUp: (_) {},
                child: SizedBox(
                  height: 184,
                  width: width,
                  child: CustomPaint(
                    painter: _CompoundChartPainter(
                      points: widget.points,
                      selectedIndex: selectedIndex,
                      fireTarget: widget.fireTarget,
                      inflectionYearOffset: widget.inflectionYearOffset,
                      principalColor: principalColor,
                      contribColor: contribColor,
                      gainColor: palette.success,
                      fireColor: palette.warning,
                      gridColor: palette.borderSecondary,
                      textColor: palette.textSecondary,
                      markerColor: palette.textPrimary,
                    ),
                  ),
                ),
              );
            },
          ),
        const SizedBox(height: SureSpacing.xs),
        _ProjectionAxis(
          firstYear: widget.points.first.calendarYear,
          lastYear: widget.points.last.calendarYear,
          target: widget.fireTarget,
          targetLabel: widget.fireLabel,
          formatMoney: widget.formatMoney,
          hidden: widget.hidden,
        ),
      ],
    );
  }
}

class _CompoundChartPainter extends CustomPainter {
  const _CompoundChartPainter({
    required this.points,
    required this.selectedIndex,
    required this.fireTarget,
    required this.inflectionYearOffset,
    required this.principalColor,
    required this.contribColor,
    required this.gainColor,
    required this.fireColor,
    required this.gridColor,
    required this.textColor,
    required this.markerColor,
  });

  final List<ProjectionYearPoint> points;
  final int? selectedIndex;
  final double? fireTarget;
  final int? inflectionYearOffset;
  final Color principalColor;
  final Color contribColor;
  final Color gainColor;
  final Color fireColor;
  final Color gridColor;
  final Color textColor;
  final Color markerColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    const topPad = 10.0;
    const bottomPad = 6.0;
    final plotHeight = math.max(1.0, size.height - topPad - bottomPad);

    var maxValue = 0.0;
    for (final p in points) {
      maxValue = math.max(maxValue, p.totalValue);
      maxValue = math.max(maxValue, p.initialCapitalPart + p.contributionsPart);
    }
    if (fireTarget != null && fireTarget! > 0 && fireTarget! <= maxValue * 1.4) {
      maxValue = math.max(maxValue, fireTarget!);
    }
    if (maxValue <= 0) maxValue = 1.0;

    double xAt(int i) => (i / (points.length - 1)) * size.width;
    double yAt(double v) =>
        topPad + plotHeight - (v.clamp(0.0, maxValue) / maxValue) * plotHeight;

    // Subtle horizontal grid lines
    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.6)
      ..strokeWidth = 1;
    for (final fraction in const [0.0, 0.33, 0.66, 1.0]) {
      final y = topPad + plotHeight * fraction;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    Path bandPath(double Function(ProjectionYearPoint) topFn,
        double Function(ProjectionYearPoint) bottomFn) {
      final path = Path()..moveTo(xAt(0), yAt(topFn(points.first)));
      for (var i = 1; i < points.length; i++) {
        path.lineTo(xAt(i), yAt(topFn(points[i])));
      }
      for (var i = points.length - 1; i >= 0; i--) {
        path.lineTo(xAt(i), yAt(bottomFn(points[i])));
      }
      path.close();
      return path;
    }

    // 1. Initial capital
    canvas.drawPath(
      bandPath((p) => p.initialCapitalPart, (_) => 0),
      Paint()..color = principalColor.withValues(alpha: 0.22),
    );

    // 2. Contributions
    canvas.drawPath(
      bandPath(
        (p) => p.initialCapitalPart + p.contributionsPart,
        (p) => p.initialCapitalPart,
      ),
      Paint()..color = contribColor.withValues(alpha: 0.26),
    );

    // 3. Compound gains (above contributions when positive)
    canvas.drawPath(
      bandPath(
        (p) => math.max(p.totalValue, p.initialCapitalPart + p.contributionsPart),
        (p) => p.initialCapitalPart + p.contributionsPart,
      ),
      Paint()..color = gainColor.withValues(alpha: 0.30),
    );

    // Top total value curve
    final totalPath = Path()..moveTo(xAt(0), yAt(points.first.totalValue));
    for (var i = 1; i < points.length; i++) {
      totalPath.lineTo(xAt(i), yAt(points[i].totalValue));
    }
    canvas.drawPath(
      totalPath,
      Paint()
        ..color = gainColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Contributions basis stroke
    final basisPath = Path()
      ..moveTo(
          xAt(0), yAt(points.first.initialCapitalPart + points.first.contributionsPart));
    for (var i = 1; i < points.length; i++) {
      basisPath.lineTo(
        xAt(i),
        yAt(points[i].initialCapitalPart + points[i].contributionsPart),
      );
    }
    canvas.drawPath(
      basisPath,
      Paint()
        ..color = contribColor.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Inflection point marker
    if (inflectionYearOffset != null &&
        inflectionYearOffset! > 0 &&
        inflectionYearOffset! < points.length) {
      final ix = xAt(inflectionYearOffset!);
      _drawDashedVertical(
        canvas,
        ix,
        topPad,
        size.height - bottomPad,
        Paint()
          ..color = gainColor.withValues(alpha: 0.65)
          ..strokeWidth = 1.2,
      );
    }

    // FIRE target dashed line
    if (fireTarget != null && fireTarget! > 0 && fireTarget! <= maxValue) {
      final fy = yAt(fireTarget!);
      _drawDashedHorizontal(
        canvas,
        fy,
        0,
        size.width,
        Paint()
          ..color = fireColor
          ..strokeWidth = 1.4,
      );
    }

    // Active scrub indicator
    if (selectedIndex != null &&
        selectedIndex! >= 0 &&
        selectedIndex! < points.length) {
      final sx = xAt(selectedIndex!);
      final sy = yAt(points[selectedIndex!].totalValue);
      canvas.drawLine(
        Offset(sx, topPad),
        Offset(sx, size.height - bottomPad),
        Paint()
          ..color = markerColor.withValues(alpha: 0.45)
          ..strokeWidth = 1.2,
      );
      canvas.drawCircle(
        Offset(sx, sy),
        4.5,
        Paint()..color = gainColor,
      );
      canvas.drawCircle(
        Offset(sx, sy),
        4.5,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CompoundChartPainter old) =>
      old.points != points ||
      old.selectedIndex != selectedIndex ||
      old.fireTarget != fireTarget ||
      old.inflectionYearOffset != inflectionYearOffset ||
      old.gainColor != gainColor;
}

/// Interactive probability cone chart for Monte Carlo P10 / P25 / P50 / P75 / P90.
class MonteCarloConeChart extends StatefulWidget {
  const MonteCarloConeChart({
    super.key,
    required this.result,
    required this.formatMoney,
    required this.pessimisticLabel,
    required this.medianLabel,
    required this.optimisticLabel,
    this.fireTarget,
    this.fireLabel,
    this.hidden = false,
  });

  final MonteCarloResult result;
  final String Function(double) formatMoney;
  final String pessimisticLabel;
  final String medianLabel;
  final String optimisticLabel;
  final double? fireTarget;
  final String? fireLabel;
  final bool hidden;

  @override
  State<MonteCarloConeChart> createState() => _MonteCarloConeChartState();
}

class _MonteCarloConeChartState extends State<MonteCarloConeChart> {
  int? _selectedIndex;

  void _updateSelection(double dx, double width) {
    final len = widget.result.calendarYears.length;
    if (len <= 1 || width <= 0) return;
    final ratio = (dx / width).clamp(0.0, 1.0);
    final idx = (ratio * (len - 1)).round();
    if (_selectedIndex != idx) setState(() => _selectedIndex = idx);
  }

  @override
  Widget build(BuildContext context) {
    final result = widget.result;
    if (result.calendarYears.isEmpty) return const SizedBox.shrink();
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context).textTheme;
    final selectedIndex = _selectedIndex;
    final index = (selectedIndex ?? result.calendarYears.length - 1)
        .clamp(0, result.calendarYears.length - 1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (selectedIndex != null) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${result.calendarYears[index]}',
                style: theme.labelLarge?.copyWith(color: palette.textSecondary),
              ),
              Text(
                widget.hidden
                    ? '••••'
                    : widget.formatMoney(result.p50Series[index]),
                style: SureMoney.tabular(
                  theme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: SureSpacing.xs),
        ],
        Wrap(
          spacing: SureSpacing.md,
          runSpacing: SureSpacing.xs,
          children: [
            _LegendValue(
              color: palette.destructive,
              label: widget.pessimisticLabel,
              value: selectedIndex == null
                  ? null
                  : widget.hidden
                      ? '•••'
                      : widget.formatMoney(result.p10Series[index]),
            ),
            _LegendValue(
              color: palette.info,
              label: widget.medianLabel,
              value: selectedIndex == null
                  ? null
                  : widget.hidden
                      ? '•••'
                      : widget.formatMoney(result.p50Series[index]),
            ),
            _LegendValue(
              color: palette.success,
              label: widget.optimisticLabel,
              value: selectedIndex == null
                  ? null
                  : widget.hidden
                      ? '•••'
                      : widget.formatMoney(result.p90Series[index]),
            ),
          ],
        ),
        const SizedBox(height: SureSpacing.md),
        if (widget.hidden)
          SizedBox(
            height: 170,
            child: Center(
              child: Text(
                '••••',
                style: theme.headlineMedium?.copyWith(color: palette.textSubdued),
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
                onHorizontalDragEnd: (_) => setState(() => _selectedIndex = null),
                child: SizedBox(
                  height: 184,
                  width: width,
                  child: CustomPaint(
                    painter: _MonteCarloPainter(
                      result: result,
                      selectedIndex: selectedIndex,
                      fireTarget: widget.fireTarget,
                      medianColor: palette.info,
                      optimisticColor: palette.success,
                      pessimisticColor: palette.destructive,
                      fireColor: palette.warning,
                      gridColor: palette.borderSecondary,
                      markerColor: palette.textPrimary,
                    ),
                  ),
                ),
              );
            },
          ),
        const SizedBox(height: SureSpacing.xs),
        _ProjectionAxis(
          firstYear: result.calendarYears.first,
          lastYear: result.calendarYears.last,
          target: widget.fireTarget,
          targetLabel: widget.fireLabel,
          formatMoney: widget.formatMoney,
          hidden: widget.hidden,
        ),
      ],
    );
  }
}

class _MonteCarloPainter extends CustomPainter {
  const _MonteCarloPainter({
    required this.result,
    required this.selectedIndex,
    required this.fireTarget,
    required this.medianColor,
    required this.optimisticColor,
    required this.pessimisticColor,
    required this.fireColor,
    required this.gridColor,
    required this.markerColor,
  });

  final MonteCarloResult result;
  final int? selectedIndex;
  final double? fireTarget;
  final Color medianColor;
  final Color optimisticColor;
  final Color pessimisticColor;
  final Color fireColor;
  final Color gridColor;
  final Color markerColor;

  @override
  void paint(Canvas canvas, Size size) {
    final len = result.calendarYears.length;
    if (len < 2) return;
    const topPad = 10.0;
    const bottomPad = 6.0;
    final plotHeight = math.max(1.0, size.height - topPad - bottomPad);

    var maxValue = result.p90Series.fold(0.0, math.max);
    if (fireTarget != null && fireTarget! > 0 && fireTarget! <= maxValue * 1.4) {
      maxValue = math.max(maxValue, fireTarget!);
    }
    if (maxValue <= 0) maxValue = 1.0;

    double xAt(int i) => (i / (len - 1)) * size.width;
    double yAt(double v) =>
        topPad + plotHeight - (v.clamp(0.0, maxValue) / maxValue) * plotHeight;

    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.6)
      ..strokeWidth = 1;
    for (final fraction in const [0.0, 0.33, 0.66, 1.0]) {
      final y = topPad + plotHeight * fraction;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    Path conePath(List<double> upper, List<double> lower) {
      final path = Path()..moveTo(xAt(0), yAt(upper.first));
      for (var i = 1; i < len; i++) {
        path.lineTo(xAt(i), yAt(upper[i]));
      }
      for (var i = len - 1; i >= 0; i--) {
        path.lineTo(xAt(i), yAt(lower[i]));
      }
      path.close();
      return path;
    }

    // Outer P10–P90 cone
    canvas.drawPath(
      conePath(result.p90Series, result.p10Series),
      Paint()..color = medianColor.withValues(alpha: 0.14),
    );
    // Inner P25–P75 cone
    canvas.drawPath(
      conePath(result.p75Series, result.p25Series),
      Paint()..color = medianColor.withValues(alpha: 0.24),
    );

    void drawLine(List<double> series, Color color, double width) {
      final path = Path()..moveTo(xAt(0), yAt(series.first));
      for (var i = 1; i < len; i++) {
        path.lineTo(xAt(i), yAt(series[i]));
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

    drawLine(result.p90Series, optimisticColor.withValues(alpha: 0.7), 1.2);
    drawLine(result.p10Series, pessimisticColor.withValues(alpha: 0.7), 1.2);
    drawLine(result.p50Series, medianColor, 2.4);

    if (fireTarget != null && fireTarget! > 0 && fireTarget! <= maxValue) {
      _drawDashedHorizontal(
        canvas,
        yAt(fireTarget!),
        0,
        size.width,
        Paint()
          ..color = fireColor
          ..strokeWidth = 1.4,
      );
    }

    if (selectedIndex != null && selectedIndex! >= 0 && selectedIndex! < len) {
      final sx = xAt(selectedIndex!);
      canvas.drawLine(
        Offset(sx, topPad),
        Offset(sx, size.height - bottomPad),
        Paint()
          ..color = markerColor.withValues(alpha: 0.45)
          ..strokeWidth = 1.2,
      );
      for (final (series, color) in [
        (result.p90Series, optimisticColor),
        (result.p50Series, medianColor),
        (result.p10Series, pessimisticColor),
      ]) {
        final sy = yAt(series[selectedIndex!]);
        canvas.drawCircle(Offset(sx, sy), 4.0, Paint()..color = color);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MonteCarloPainter old) =>
      old.result != result ||
      old.selectedIndex != selectedIndex ||
      old.fireTarget != fireTarget;
}

class _ProjectionAxis extends StatelessWidget {
  const _ProjectionAxis({
    required this.firstYear,
    required this.lastYear,
    required this.target,
    required this.targetLabel,
    required this.formatMoney,
    required this.hidden,
  });

  final int firstYear, lastYear;
  final double? target;
  final String? targetLabel;
  final String Function(double) formatMoney;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final palette = SureColors.of(context).palette;
    final style = Theme.of(context)
        .textTheme
        .labelSmall
        ?.copyWith(color: palette.textSecondary);
    final amount = target;
    return Row(
      spacing: SureSpacing.xs,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text('$firstYear', style: style),
        if (amount != null && amount > 0 && targetLabel != null)
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: SureSpacing.xs,
              children: [
                Container(width: 10, height: 2, color: palette.warning),
                Flexible(
                  child: Text(
                    '$targetLabel · ${hidden ? '•••' : formatMoney(amount)}',
                    textAlign: TextAlign.center,
                    style: style,
                  ),
                ),
              ],
            ),
          ),
        Text('$lastYear', style: style),
      ],
    );
  }
}

class _LegendValue extends StatelessWidget {
  const _LegendValue({
    required this.color,
    required this.label,
    this.value,
  });

  final Color color;
  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context).textTheme;
    final labelStyle = theme.labelSmall?.copyWith(color: palette.textSecondary);
    final value = this.value;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: value == null
              ? Text(label, style: labelStyle)
              : Text.rich(
                  TextSpan(
                    text: '$label · ',
                    style: labelStyle,
                    children: [
                      TextSpan(
                        text: value,
                        style: SureMoney.tabular(
                          theme.labelSmall
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

void _drawDashedHorizontal(
  Canvas canvas,
  double y,
  double startX,
  double endX,
  Paint paint,
) {
  const dash = 5.0;
  const gap = 4.0;
  var x = startX;
  while (x < endX) {
    canvas.drawLine(Offset(x, y), Offset(math.min(x + dash, endX), y), paint);
    x += dash + gap;
  }
}

void _drawDashedVertical(
  Canvas canvas,
  double x,
  double startY,
  double endY,
  Paint paint,
) {
  const dash = 4.0;
  const gap = 4.0;
  var y = startY;
  while (y < endY) {
    canvas.drawLine(Offset(x, y), Offset(x, math.min(y + dash, endY)), paint);
    y += dash + gap;
  }
}
