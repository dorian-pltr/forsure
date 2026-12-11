import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sure_mobile/l10n/app_localizations.dart';
import 'package:sure_mobile/models/account.dart';
import 'package:sure_mobile/models/account_holding.dart';
import 'package:sure_mobile/models/fee_analysis.dart';
import 'package:sure_mobile/services/fee_config_storage.dart';
import 'package:sure_mobile/providers/privacy_provider.dart';
import 'package:sure_mobile/screens/fee_analyzer_screen.dart';
import 'package:sure_mobile/services/investments_service.dart';
import 'package:sure_mobile/theme/sure_theme.dart';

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
