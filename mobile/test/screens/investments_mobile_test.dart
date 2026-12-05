import 'dart:convert';
import 'dart:io';
import '../support/mobile_preview.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sure_mobile/l10n/app_localizations.dart';
import 'package:sure_mobile/models/account.dart';
import 'package:sure_mobile/models/user.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sure_mobile/models/account_holding.dart';
import 'package:sure_mobile/models/portfolio_history.dart';
import 'package:sure_mobile/providers/auth_provider.dart';
import 'package:sure_mobile/providers/privacy_provider.dart';
import 'package:sure_mobile/screens/investments_screen.dart';
import 'package:sure_mobile/services/investments_service.dart';
import 'package:sure_mobile/services/portfolio_report.dart';
import 'package:sure_mobile/theme/sure_theme.dart';
import 'package:sure_mobile/widgets/cash_flow_donut_chart.dart';
import 'package:sure_mobile/widgets/portfolio_curve.dart';

class _Auth extends AuthProvider {
  @override
  User get user => User(
      id: 'synthetic',
      email: 'demo@example.invalid',
      uiLayout: 'dashboard',
      aiEnabled: false);
  @override
  Future<String?> getValidAccessToken() async => 'fixture';
}

class _Fixtures extends InvestmentsService {
  final date = DateTime.utc(2026, 10, 5);
  @override
  Future<List<InvestmentAccount>> positions(String token) async {
    return [
      InvestmentAccount(
          Account(
              id: 'demo',
              name: 'Portefeuille démo',
              balance: '1520.00',
              currency: 'EUR',
              accountType: 'investment'),
          [
            for (final asset in [
              (
                'ALP',
                'Fonds indiciel international à capitalisation et réplication physique',
                1020
              ),
              ('NOVA', 'Nova Technologies', 500)
            ])
              AccountHolding(
                  id: asset.$1,
                  securityId: asset.$1,
                  ticker: asset.$1,
                  securityName: asset.$2,
                  date: date,
                  quantity: '10',
                  averageCost: asset.$1 == 'ALP' ? '95' : '51',
                  priceDate: date,
                  price: (asset.$3 / 10).toString(),
                  amount: asset.$3.toString(),
                  currency: 'EUR')
          ])
    ];
  }

  @override
  Future<PortfolioReport> report(List<InvestmentAccount> wallets, String token,
      DateTime? start, DateTime end,
      {bool Function()? cancelled}) async {
    final report = PortfolioReport();
    List<ReturnDay> days(List<int> amounts) => [
          for (var i = 1; i < amounts.length; i++)
            ReturnDay(
                date.add(Duration(days: i - 1)), amounts[i - 1], amounts[i])
        ];
    report.securities[(currency: 'EUR', security: 'ALP')] = [
      days([95000, 96350, 96830, 95780, 99900, 102000])
    ];
    report.securities[(currency: 'EUR', security: 'NOVA')] = [
      days([51000, 51800, 50200, 51300, 51000, 50000])
    ];
    report.wallets[(account: 'demo', currency: 'EUR')] =
        days([146000, 148150, 147030, 147080, 150900, 152000]);
    return report;
  }
}

void main() {
  test('every English message has a French catalog entry', () {
    Set<String> keys(String lang) =>
        (jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync()) as Map)
            .keys
            .cast<String>()
            .where((s) => !s.startsWith('@'))
            .toSet();
    expect(keys('en').difference(keys('fr')), isEmpty);
  });

  testWidgets(
      'incomplete flows offer a market value but no invented capital or return',
      (tester) async {
    final points = [
      ReturnPoint(
          ReturnDay(DateTime.utc(2026, 1, 1), 100, 110, verified: false),
          null,
          null)
    ];
    Widget screen(bool rate) => MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
            body: PortfolioCurve(
                points: points,
                rate: rate,
                currency: 'EUR',
                scale: 100,
                locale: 'fr')));
    await tester.pumpWidget(screen(false));
    await tester.pumpAndSettle();
    expect(find.textContaining('Valeur de marché'), findsOneWidget);
    expect(find.textContaining('Capital net'), findsNothing);
    await tester.pumpWidget(screen(true));
    await tester.pumpAndSettle();
    expect(find.text('Performance indisponible'), findsOneWidget);
    expect(find.byKey(const ValueKey('portfolio-plot')), findsNothing);
  });
  for (final width in [320.0, 390.0]) {
    testWidgets('French investment tabs and chart gestures at $width points',
        (tester) async {
      final dark = width == 320;
      tester.view.physicalSize = Size(width, dark ? 700 : 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await loadPreviewFonts(tester);
      SharedPreferences.setMockInitialValues({});
      final privacy = PrivacyProvider(initialHidden: false);
      final fixtures = _Fixtures();
      addTearDown(fixtures.close);
      await tester.pumpWidget(MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>(create: (_) => _Auth()),
            ChangeNotifierProvider<PrivacyProvider>.value(value: privacy)
          ],
          child: MaterialApp(
              locale: const Locale('fr'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              theme: (dark ? SureTheme.dark : SureTheme.light)
                  .copyWith(platform: TargetPlatform.iOS),
              builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(dark ? 1.25 : 1)),
                  child:
                      RepaintBoundary(key: const Key('frame'), child: child!)),
              home: InvestmentsScreen(service: fixtures))));
      await tester.pumpAndSettle();
      expect(find.text('ALP'), findsOneWidget);
      expect(find.text('NOVA'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await capture(tester, 'positions-${width.toInt()}');
      Future<void> choice(String current, String next) async {
        await tester.tap(find.byTooltip(current));
        await tester.pumpAndSettle();
        await tester.tap(find.byWidgetPredicate((w) =>
            w is CheckedPopupMenuItem &&
            w.child is Text &&
            (w.child as Text).data == next));
        await tester.pumpAndSettle();
      }

      await choice('Par titre', 'Par portefeuille');
      expect(find.text('Portefeuille démo'), findsOneWidget);
      await tester.tap(find.text('Portefeuille démo'));
      await tester.pumpAndSettle();
      expect(find.text('NOVA'), findsOneWidget);
      await choice('Par portefeuille', 'Par titre');
      await choice('Valeur', 'Rendement');
      await choice('1 mois', '3 mois');
      await choice('3 mois', 'Dates libres');
      expect(find.byType(DateRangePickerDialog), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('ALP'));
      await tester.pumpAndSettle();
      expect(find.text('PRU'), findsOneWidget);
      await capture(tester, 'detail-${width.toInt()}');
      await tester.drag(
          find.byType(DraggableScrollableSheet), const Offset(0, -320));
      await tester.pumpAndSettle();
      expect(find.text('Date de position'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Répartition'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Objectifs de répartition'));
      await tester.pumpAndSettle();
      expect(find.byType(TextFormField), findsOneWidget);
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Crypto uniquement'));
      await tester.pumpAndSettle();
      expect(find.byType(CashFlowDonutChart), findsNothing);
      await tester.tap(find.text('Crypto uniquement'));
      await tester.pumpAndSettle();
      final donut = find.byType(CashFlowDonutChart);
      final center = tester.getCenter(donut);
      await tester.tapAt(center + const Offset(91, 0));
      await tester.pumpAndSettle();
      expect(tester.widget<CashFlowDonutChart>(donut).selectedIndex, 0);
      final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await pointer.addPointer(location: Offset.zero);
      await pointer.moveTo(center - const Offset(91, 0));
      await tester.pumpAndSettle();
      expect(tester.widget<CashFlowDonutChart>(donut).selectedIndex, 1);
      await capture(tester, 'allocation-${width.toInt()}');
      await pointer.removePointer();
      await tester.tap(find.text('Performance').first);
      await tester.pumpAndSettle();
      final plot = find.byKey(const ValueKey('portfolio-plot'));
      final rect = tester.getRect(plot);
      await tester.tapAt(rect.centerLeft + const Offset(1, 0));
      await tester.pumpAndSettle();
      expect(find.text('4 oct. 2026'), findsOneWidget);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(rect.centerRight - const Offset(1, 0));
      await tester.pumpAndSettle();
      expect(find.text('9 oct. 2026'), findsOneWidget);
      await mouse.removePointer();
      await tester.dragFrom(
          rect.centerLeft + const Offset(3, 0), Offset(rect.width * .8, 0));
      await tester.pumpAndSettle();
      expect(find.text('4 oct. 2026'), findsNothing);
      await capture(tester, 'performance-${width.toInt()}');
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(tester.widget<PortfolioCurve>(find.byType(PortfolioCurve)).rate,
          isTrue);
      await tester.tap(find.byIcon(Icons.visibility_outlined));
      await tester.pumpAndSettle();
      expect(find.byType(PortfolioCurve), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
