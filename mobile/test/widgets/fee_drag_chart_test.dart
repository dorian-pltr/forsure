import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sure_mobile/models/fee_analysis.dart';
import 'package:sure_mobile/theme/sure_theme.dart';
import 'package:sure_mobile/widgets/fee_drag_chart.dart';

const _points = [
  FeeDragPoint(
    yearOffset: 0,
    calendarYear: 2026,
    currentFeeValue: 10000,
    targetFeeValue: 10200,
  ),
  FeeDragPoint(
    yearOffset: 1,
    calendarYear: 2027,
    currentFeeValue: 11000,
    targetFeeValue: 11400,
  ),
  FeeDragPoint(
    yearOffset: 2,
    calendarYear: 2028,
    currentFeeValue: 12000,
    targetFeeValue: 12600,
  ),
];

Future<void> _pumpChart(WidgetTester tester) => tester.pumpWidget(
      MaterialApp(
        theme: SureTheme.light,
        home: Scaffold(
          body: FeeDragChart(
            points: _points,
            formatMoney: (value) => '€${value.round()}',
            currentLabel: 'Current (0.60%)',
            targetLabel: 'Target (0.20%)',
            dragLabel: 'Lost to fees',
          ),
        ),
      ),
    );

Finder _plot() => find.descendant(
      of: find.byType(FeeDragChart),
      matching: find.byType(GestureDetector),
    );

void main() {
  testWidgets('keeps the legend without repeating point values at rest',
      (tester) async {
    final semantics = tester.ensureSemantics();
    addTearDown(semantics.dispose);
    await _pumpChart(tester);

    expect(find.text('Current'), findsOneWidget);
    expect(find.text('Target'), findsOneWidget);
    expect(find.text('Lost to fees'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
    expect(find.textContaining('€'), findsNothing);
    expect(find.text('Lost to fees: €400'), findsNothing);
  });

  testWidgets('shows values for the selected or scrubbed point only',
      (tester) async {
    final semantics = tester.ensureSemantics();
    addTearDown(semantics.dispose);
    await _pumpChart(tester);

    final plot = tester.getRect(_plot());
    await tester.tapAt(Offset(plot.center.dx, plot.center.dy));
    await tester.pump();

    expect(find.text('2027'), findsOneWidget);
    expect(find.text('Lost to fees: €400'), findsOneWidget);
    expect(find.text('€11000'), findsOneWidget);
    expect(find.text('€11400'), findsOneWidget);
    expect(find.bySemanticsLabel('€11000'), findsOneWidget);
    expect(find.bySemanticsLabel('€11400'), findsOneWidget);

    final gesture = await tester.startGesture(
      Offset(plot.center.dx, plot.center.dy),
    );
    await gesture.moveTo(Offset(plot.right - 1, plot.center.dy));
    await tester.pump();

    expect(find.text('2028'), findsNWidgets(2));
    expect(find.text('Lost to fees: €600'), findsOneWidget);
    expect(find.text('€12000'), findsOneWidget);
    expect(find.text('€12600'), findsOneWidget);
    expect(find.text('€11000'), findsNothing);
    expect(find.text('€11400'), findsNothing);

    await gesture.up();
    await tester.pump();

    expect(find.textContaining('€'), findsNothing);
    expect(find.text('Current'), findsOneWidget);
    expect(find.text('Target'), findsOneWidget);
  });
}
