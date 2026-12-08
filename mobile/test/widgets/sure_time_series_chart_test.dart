import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sure_mobile/theme/sure_tokens.dart';
import 'package:sure_mobile/widgets/sure_time_series_chart.dart';

const _plotKey = ValueKey('test-plot');

Future<void> _pumpChart(
  WidgetTester tester,
  List<ChartPoint> points, {
  bool colorBySign = false,
}) =>
    tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SureTimeSeriesChart(
          label: 'History',
          points: points,
          formatValue: (value) => value.toStringAsFixed(2),
          colorBySign: colorBySign,
          plotKey: _plotKey,
        ),
      ),
    ));

Finder _paintedPlot() => find.descendant(
      of: find.byKey(_plotKey),
      matching: find.byType(CustomPaint),
    );

PaintPattern _curveColor(Color color) => paints
  ..path(style: PaintingStyle.fill)
  ..path(color: color, style: PaintingStyle.stroke);

Future<void> _selectFirstPoint(WidgetTester tester) async {
  final plot = tester.getRect(find.byKey(_plotKey));
  await tester.tapAt(Offset(plot.left + 1, plot.center.dy));
  await tester.pump();
}

void main() {
  testWidgets('a falling value stays blue when inspecting the chart',
      (tester) async {
    await _pumpChart(tester, [
      (date: DateTime(2025, 12, 31), value: 120),
      (date: DateTime(2026, 1, 1), value: 100),
    ]);

    final blueLine = _curveColor(SureTokens.light.info);
    expect(_paintedPlot(), blueLine);
    expect(find.text('Dec 31, 2025'), findsOneWidget);
    expect(find.text('Jan 1, 2026'), findsNWidgets(2));

    await _selectFirstPoint(tester);
    expect(_paintedPlot(), blueLine);
    expect(find.text('Dec 31, 2025'), findsNWidgets(2));
  });

  testWidgets('return color follows the sign of the selected point',
      (tester) async {
    await _pumpChart(
        tester,
        [
          (date: DateTime(2026, 1, 1), value: 0.05),
          (date: DateTime(2026, 1, 2), value: -0.02),
        ],
        colorBySign: true);

    expect(_paintedPlot(), _curveColor(SureTokens.light.destructive));
    expect(find.text('Jan 1'), findsOneWidget);
    expect(find.text('Jan 2'), findsOneWidget);

    await _selectFirstPoint(tester);
    expect(_paintedPlot(), _curveColor(SureTokens.light.success));
  });
}
