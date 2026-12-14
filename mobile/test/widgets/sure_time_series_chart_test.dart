import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sure_mobile/theme/sure_tokens.dart';
import 'package:sure_mobile/widgets/sure_time_series_chart.dart';

const _plotKey = ValueKey('test-plot');

Future<void> _pumpChart(
  WidgetTester tester,
  List<ChartPoint> points, {
  bool colorBySign = false,
  Map<DateTime, String> partialDateLabels = const {},
  DateTime? start,
  DateTime? end,
}) =>
    tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SureTimeSeriesChart(
          label: 'History',
          points: points,
          formatValue: (value) => value.toStringAsFixed(2),
          colorBySign: colorBySign,
          partialDateLabels: partialDateLabels,
          plotKey: _plotKey,
          start: start,
          end: end,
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

bool _dash(Symbol method, List<dynamic> args) =>
    method == #drawLine && (args.last as Paint).style == PaintingStyle.stroke;

PaintPattern _marker(PaintingStyle style) => paints
  ..something((method, args) =>
      method == #drawCircle &&
      args[1] == 3.8 &&
      (args.last as Paint).style == style);

void main() {
  testWidgets('a partial value is dashed and qualified only for VoiceOver',
      (tester) async {
    final last = DateTime(2026, 1, 2);
    await _pumpChart(tester, [
      (date: DateTime(2026, 1, 1), value: 110),
      (date: last, value: 100),
    ], partialDateLabels: {
      last: 'Jan 2, 2026 · Partial'
    });

    expect(
        _paintedPlot(),
        paints
          ..something(_dash)
          ..something(_dash));
    expect(_paintedPlot(), _marker(PaintingStyle.stroke));
    expect(_paintedPlot(), isNot(paints..path(style: PaintingStyle.fill)));
    expect(find.textContaining('Partial'), findsNothing);
    final semantics = tester.widget<Semantics>(find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'History'));
    expect(semantics.properties.value, contains('Partial'));

    await _selectFirstPoint(tester);
    expect(_paintedPlot(), _marker(PaintingStyle.fill));
    expect(_paintedPlot(), isNot(_marker(PaintingStyle.stroke)));
  });

  testWidgets('a missing day leaves a gap even next to a partial value',
      (tester) async {
    final first = DateTime(2026, 1, 1);
    await _pumpChart(tester, [
      (date: first, value: 110),
      (date: DateTime(2026, 1, 3), value: 100),
    ], partialDateLabels: {
      first: 'Partial'
    });
    expect(_paintedPlot(), isNot(paints..something(_dash)));
    expect(_paintedPlot(), isNot(paints..path()));
  });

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

  testWidgets('resting chart retains requested date and price axes',
      (tester) async {
    await _pumpChart(
      tester,
      [
        (date: DateTime(2026, 1, 2), value: 80),
        (date: DateTime(2026, 1, 3), value: 103),
      ],
      start: DateTime(2026, 1),
      end: DateTime(2026, 1, 4),
    );

    expect(find.text('80.00'), findsOneWidget);
    expect(find.text('103.00'), findsNWidgets(2));
    expect(find.text('Jan 1'), findsOneWidget);
    expect(find.text('Jan 4'), findsOneWidget);
    expect(find.text('Jan 3, 2026'), findsOneWidget);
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
