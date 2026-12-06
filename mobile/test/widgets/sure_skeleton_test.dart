import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sure_mobile/theme/sure_theme.dart';
import 'package:sure_mobile/widgets/sure_return_text.dart';
import 'package:sure_mobile/widgets/sure_skeleton.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(
        theme: SureTheme.dark,
        home: Scaffold(body: Center(child: child)),
      );

  testWidgets('SureSkeleton shows shimmer when loading and child when loaded',
      (tester) async {
    await tester.pumpWidget(wrap(const SureSkeleton(
      isLoading: true,
      width: 100,
      height: 16,
      child: Text('Loaded value'),
    )));
    expect(find.text('Loaded value'), findsNothing);
    expect(find.byType(SureSkeleton), findsOneWidget);

    await tester.pumpWidget(wrap(const SureSkeleton(
      isLoading: false,
      width: 100,
      height: 16,
      child: Text('Loaded value'),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Loaded value'), findsOneWidget);
  });

  testWidgets('SureReturnText switches cleanly between shimmer and values',
      (tester) async {
    await tester.pumpWidget(wrap(const SureReturnText(
      amount: -596.55,
      amountText: '-596,55 €',
      percent: -0.4094,
      percentText: '-40,94 %',
      isLoading: true,
    )));
    expect(find.byType(SureSkeleton), findsOneWidget);
    expect(find.textContaining('-596,55 €'), findsNothing);

    await tester.pumpWidget(wrap(const SureReturnText(
      amount: -27.68,
      amountText: '-27,68 €',
      percent: 0.0807,
      percentText: '+8,07 %',
      isLoading: false,
    )));
    await tester.pumpAndSettle();
    expect(find.byType(SureSkeleton), findsNothing);
    expect(find.textContaining('-27,68 €'), findsOneWidget);
    expect(find.textContaining('+8,07 %'), findsOneWidget);
  });
}
