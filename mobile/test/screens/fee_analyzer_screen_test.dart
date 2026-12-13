import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sure_mobile/l10n/app_localizations.dart';
import 'package:sure_mobile/models/account.dart';
import 'package:sure_mobile/models/account_holding.dart';
import 'package:sure_mobile/models/fee_analysis.dart';
import 'package:sure_mobile/services/fee_analysis_engine.dart';
import 'package:sure_mobile/services/fee_config_storage.dart';
import 'package:sure_mobile/providers/privacy_provider.dart';
import 'package:sure_mobile/screens/fee_analyzer_screen.dart';
import 'package:sure_mobile/services/investments_service.dart';
import 'package:sure_mobile/theme/sure_theme.dart';
import 'package:sure_mobile/widgets/fee_drag_chart.dart';
import 'package:sure_mobile/widgets/sure_card.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget buildApp(
      {PrivacyProvider? privacy, Locale locale = const Locale('en')}) {
    final wallet = InvestmentAccount(
      Account(
        id: 'pea1',
        name: 'PEA IBKR',
        balance: '10000.00',
        currency: 'EUR',
        classification: 'asset',
        accountType: 'investment',
      ),
      [
        AccountHolding(
          id: 'h1',
          date: DateTime.utc(2026, 12, 9),
          quantity: '10',
          price: '1000',
          amount: '10000',
          amountDecimal: '10000',
          currency: 'EUR',
          ticker: 'LQQ',
          securityName: 'Amundi Nasdaq 2x',
        ),
      ],
    );
    const realFees = RealFeesSummary(
      currency: 'EUR',
      totalFees: 24.5,
      tradingFees: 14.5,
      accountFees: 10.0,
      tradedVolume: 5000,
      feeEventCount: 3,
      byAccount: [FeeBreakdownEntry(label: 'PEA IBKR', amount: 14.5, count: 2)],
      bySecurity: [FeeBreakdownEntry(label: 'LQQ', amount: 14.5, count: 2)],
    );

    return ChangeNotifierProvider<PrivacyProvider>.value(
      value: privacy ?? PrivacyProvider(),
      child: MaterialApp(
        theme: SureTheme.light,
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: FeeAnalyzerScreen(
          currency: 'EUR',
          storage: const FeeConfigStorage('test'),
          initialWallets: [wallet],
          initialRealFees: realFees,
        ),
      ),
    );
  }

  testWidgets('switches across the Paid, TER & fees, and Impact tabs',
      (tester) async {
    tester.view.physicalSize = const Size(500, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('Fee Analyzer'), findsOneWidget);
    expect(find.text('Total fees paid'), findsOneWidget);
    expect(find.text('PEA IBKR'), findsOneWidget);

    await tester.tap(find.text('TER & fees'));
    await tester.pumpAndSettle();
    expect(find.text('Weighted ongoing fee rate'), findsOneWidget);
    expect(find.text('LQQ'), findsOneWidget);

    await tester.tap(find.text('Impact'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Compounded cost of fees'), findsOneWidget);
    expect(
      find.text('Current 0.60% vs target 0.20%'),
      findsOneWidget,
    );

    final drag = FeeAnalysisEngine.simulateFeeDrag(
      startingCapital: 10000,
      monthlyContribution: 500,
      grossAnnualReturn: 0.075,
      currentFeeRate: 0.006,
      targetFeeRate: 0.002,
      horizonYears: 30,
    );
    final total = NumberFormat.simpleCurrency(
      locale: 'en',
      name: 'EUR',
      decimalDigits: 0,
    ).format(drag.points.last.cumulativeLoss);
    expect(find.text(total), findsOneWidget);

    final chart = find.byType(FeeDragChart);
    expect(
      find.descendant(of: chart, matching: find.textContaining('€')),
      findsNothing,
    );
    expect(
      find.descendant(of: chart, matching: find.textContaining('%')),
      findsNothing,
    );
  });

  testWidgets('shows only milestones strictly shorter than the horizon',
      (tester) async {
    tester.view.physicalSize = const Size(500, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Impact'));
    await tester.pumpAndSettle();

    final summary = find.byType(SureCard).first;
    Finder milestone(String label) =>
        find.descendant(of: summary, matching: find.text(label));

    expect(milestone('10 yrs'), findsOneWidget);
    expect(milestone('20 yrs'), findsOneWidget);
    expect(milestone('30 yrs'), findsNothing);

    final horizonSlider = find.byType(Slider).last;
    tester.widget<Slider>(horizonSlider).onChanged!(20);
    await tester.pump();

    expect(milestone('10 yrs'), findsOneWidget);
    expect(milestone('20 yrs'), findsNothing);
    expect(milestone('30 yrs'), findsNothing);

    tester.widget<Slider>(horizonSlider).onChanged!(10);
    await tester.pump();

    expect(milestone('10 yrs'), findsNothing);
    expect(milestone('20 yrs'), findsNothing);
    expect(milestone('30 yrs'), findsNothing);
  });

  testWidgets('French fee tabs stay readable on a 320 pixel screen',
      (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(buildApp(locale: const Locale('fr')));
    await tester.pumpAndSettle();
    for (final label in ['Payés', 'TER et frais', 'Impact']) {
      final tab = tester.widget<Text>(find.text(label));
      expect(tab.maxLines, isNull);
      expect(tab.overflow, isNull);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('masks amounts when privacy mode is enabled', (tester) async {
    final privacy = PrivacyProvider();
    await tester.pumpWidget(buildApp(privacy: privacy));
    await tester.pumpAndSettle();

    privacy.toggle();
    await tester.pumpAndSettle();

    expect(find.textContaining('24.50'), findsNothing);
    expect(find.textContaining('•'), findsWidgets);
  });
}
