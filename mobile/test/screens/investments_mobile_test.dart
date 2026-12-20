import 'dart:async';
import 'dart:convert';
import 'package:sure_mobile/widgets/sure_status.dart';
import 'package:sure_mobile/widgets/portfolio_history_sheet.dart';
import 'dart:io';
import '../support/mobile_preview.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/cupertino.dart'
    show CupertinoActivityIndicator, CupertinoSliverRefreshControl;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/intl.dart';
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
import 'package:sure_mobile/services/cache_repository.dart';
import 'package:sure_mobile/services/investments_service.dart';
import 'package:sure_mobile/services/portfolio_report.dart';
import 'package:sure_mobile/theme/sure_theme.dart';
import 'package:sure_mobile/utils/finance_display.dart';
import 'package:sure_mobile/widgets/cash_flow_donut_chart.dart';
import 'package:sure_mobile/widgets/portfolio_curve.dart';
import 'package:sure_mobile/widgets/sure_card.dart';
import 'package:sure_mobile/widgets/sure_gain_badge.dart';
import 'package:sure_mobile/widgets/sure_time_series_chart.dart';
import 'package:sure_mobile/widgets/sure_chart_periods.dart';
import 'package:sure_mobile/widgets/sure_refresh_scroll_view.dart';
import 'package:sure_mobile/widgets/sure_segmented_control.dart';
import 'package:sure_mobile/widgets/position_market_panel.dart';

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
  _Fixtures({
    DateTime? date,
    this.completeOneMonth = false,
    this.accountType = 'investment',
  })  : date = date ?? DateTime.utc(2026, 10, 5),
        super(
          client: MockClient(_marketResponse),
          cache: CacheRepository(persistence: MemoryCachePersistence()),
        );

  static Future<http.Response> _marketResponse(http.Request request) async {
    final params = request.url.queryParameters;
    if (request.url.path.startsWith('/api/v1/securities/')) {
      return http.Response.bytes(
          utf8.encode(jsonEncode({'exchange_name': 'Bourse démo'})), 200);
    }
    if (request.url.path == '/api/v1/security_prices') {
      final end = DateTime.parse(params['end_date']!);
      final start = DateTime.parse(params['start_date']!);
      return http.Response(jsonEncode({
        'security_prices': [
          for (final (daysAgo, price, carried) in [
            (2, '103', false), (4, '92', false), (6, '50', true), (15, '80', false)
          ])
            if (!end.subtract(Duration(days: daysAgo)).isBefore(start))
              {
                'date': isoDay(end.subtract(Duration(days: daysAgo))),
                'price_amount': price,
                'currency': params['currency'],
                'security': {'id': params['security_id']},
                'carried_forward': carried,
              },
        ],
      }), 200);
    }
    return http.Response('{}', 404);
  }

  final DateTime date;
  final bool completeOneMonth;
  final String accountType;
  @override
  Future<List<InvestmentAccount>> positions(String token) async {
    return [
      InvestmentAccount(
          Account(
              id: 'demo',
              name: 'Portefeuille démo',
              balance: '1520.00',
              currency: 'EUR',
              accountType: accountType),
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
                  averageCost: asset.$1 == 'ALP' ? '95' : '50',
                  priceDate: asset.$1 == 'ALP'
                      ? date.subtract(const Duration(days: 3))
                      : date,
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
    List<ReturnDay> positionDays(List<int> amounts) {
      if (!completeOneMonth || start == null || end.difference(start).inDays > 31) {
        return days(amounts);
      }
      if (end.difference(start).inDays == 6) {
        return [
          for (var day = start;
              day.isBefore(end);
              day = day.add(const Duration(days: 1)))
            ReturnDay(day, amounts.last - 3500, amounts.last - 3500),
          ReturnDay(end, amounts.last - 3500, amounts.last),
        ];
      }
      final firstChange = end.subtract(Duration(days: amounts.length - 2));
      return [
        for (var day = start; day.isBefore(firstChange);
            day = day.add(const Duration(days: 1)))
          ReturnDay(day, amounts.first, amounts.first),
        for (var i = 1; i < amounts.length; i++)
          ReturnDay(firstChange.add(Duration(days: i - 1)),
              amounts[i - 1], amounts[i]),
      ];
    }
    report.securities[(currency: 'EUR', security: 'ALP')] = [
      positionDays([95000, 96350, 96830, 95780, 99900, 102000])
    ];
    report.securities[(currency: 'EUR', security: 'NOVA')] = [
      positionDays([51000, 51800, 50200, 51300, 51000, 50000])
    ];
    report.trades[(currency: 'EUR', security: 'ALP')] = [
      for (final (label, age) in [('Achat récent', 2), ('Achat test', 15)])
        if (start == null || !end.subtract(Duration(days: age)).isBefore(start))
          {
            'name': label,
            'date': isoDay(end.subtract(Duration(days: age))),
            'amount': '-102,00 €',
            'amount_currency': 'EUR',
            'currency': 'EUR',
            'fee_decimal': '0.75',
            'account': {'id': 'demo', 'name': 'Portefeuille démo'},
          },
    ];
    for (final entry in report.securities.entries) {
      report.positionWallets[('demo', entry.key)] = entry.value.single;
    }
    report.wallets[(account: 'demo', currency: 'EUR')] = [
      ...days([146000, 148150, 147030, 147080]),
      ReturnDay(date.add(const Duration(days: 3)), 147080, 150900,
          inflow: 3000),
      ReturnDay(date.add(const Duration(days: 4)), 150900, 152000),
    ];
    return report;
  }
}

class _RetryFixture extends _Fixtures {
  final initial = Completer<List<InvestmentAccount>>();
  int requests = 0;
  @override
  Future<List<InvestmentAccount>> positions(String token) =>
      ++requests == 1 ? initial.future : super.positions(token);
}

class _DelayedHistoryFixture extends _Fixtures {
  final resume = Completer<void>();
  int historyRequests = 0;

  @override
  Future<PortfolioReport> report(List<InvestmentAccount> wallets, String token,
      DateTime? start, DateTime end,
      {bool Function()? cancelled}) async {
    if (++historyRequests > 1) await resume.future;
    return super.report(wallets, token, start, end, cancelled: cancelled);
  }
}

class _PartialFixtures extends _Fixtures {
  _PartialFixtures({super.accountType})
      : super(date: dayOf(DateTime.now()).subtract(const Duration(days: 30)));

  @override
  Future<List<InvestmentAccount>> positions(String token) async => [
        ...await super.positions(token),
        InvestmentAccount(
            Account(
                id: 'second',
                name: 'Compte récent',
                currency: 'EUR',
                balance: '15',
                accountType: 'crypto'),
            [])
      ];
  @override
  Future<PortfolioReport> report(List<InvestmentAccount> wallets, String token,
      DateTime? start, DateTime end,
      {bool Function()? cancelled}) async {
    final report =
        await super.report(wallets, token, start, end, cancelled: cancelled);
    const older = (account: 'demo', currency: 'EUR');
    report.cryptoInvested[older] = report.wallets[older]!;
    report.wallets[(account: 'second', currency: 'EUR')] = [
      ReturnDay(date.add(const Duration(days: 2)), 1500, 1500),
      ReturnDay(date.add(const Duration(days: 3)), 1500, 1600, verified: false),
      ReturnDay(date.add(const Duration(days: 4)), 1600, 1600)
    ];
    const key = (account: 'second', currency: 'EUR');
    report.cryptoInvested[key] = [
      for (final d in report.wallets[key]!)
        ReturnDay(d.date, d.open - 600, d.close - 600, verified: d.verified)
    ];
    return report;
  }
}

class _UnavailableFixtures extends _Fixtures {
  @override
  Future<PortfolioReport> report(List<InvestmentAccount> wallets, String token,
      DateTime? start, DateTime end,
      {bool Function()? cancelled}) async =>
      PortfolioReport();
}

class _MultiLotFixtures extends _Fixtures {
  @override
  Future<List<InvestmentAccount>> positions(String token) async {
    final demo = (await super.positions(token)).single;
    final alpha = demo.positions!.firstWhere((p) => p.securityId == 'ALP');
    return [
      demo,
      InvestmentAccount(
          Account(
              id: 'second',
              name: 'Second wallet',
              balance: '200',
              currency: 'EUR',
              accountType: 'investment'),
          [
            AccountHolding(
                id: 'ALP-second',
                securityId: 'ALP',
                ticker: 'ALP',
                securityName: alpha.securityName,
                date: date,
                quantity: '2',
                averageCost: '90',
                priceDate: date,
                price: '100',
                amount: '200',
                currency: 'EUR')
          ]),
    ];
  }
}

class _BalancedFixtures extends _Fixtures {
  @override
  Future<List<InvestmentAccount>> positions(String token) async {
    final account = Account(
        id: 'balanced',
        name: 'Portefeuille équilibré',
        balance: '500',
        currency: 'EUR',
        accountType: 'investment');
    return [
      InvestmentAccount(account, [
        for (final ticker in ['ALP', 'BTC', 'ETH', 'NOVA', 'SOL'])
          AccountHolding(
              id: ticker,
              securityId: ticker,
              ticker: ticker,
              securityName: ticker,
              date: date,
              quantity: '1',
              averageCost: '90',
              priceDate: date,
              price: '100',
              amount: '100',
              currency: 'EUR')
      ])
    ];
  }
}

class _MultiYearFixtures extends _Fixtures {
  @override
  Future<PortfolioReport> report(List<InvestmentAccount> wallets, String token,
      DateTime? start, DateTime end,
      {bool Function()? cancelled}) async {
    final report =
        await super.report(wallets, token, start, end, cancelled: cancelled);
    final historical = DateTime.utc(2025, 12, 31);
    if (start == null || !start.isAfter(historical)) {
      for (final days in report.wallets.values) {
        days.insert(0, ReturnDay(historical, 140000, 140000));
      }
    }
    return report;
  }
}

class _DatedPortfolio extends _Fixtures {
  _DatedPortfolio() : super(date: dayOf(DateTime.now()));

  final ready = Completer<void>();

  DateTime get yesterday => date.subtract(const Duration(days: 1));

  @override
  Future<List<InvestmentAccount>> positions(String token) async {
    final demo = (await super.positions(token)).single;
    return [
      InvestmentAccount(
          Account(
              id: 'demo',
              name: demo.account.name,
              balance: '1486',
              cashBalanceCents: 600,
              currency: 'EUR',
              accountType: 'investment',
              balanceDate: yesterday),
          demo.positions),
      InvestmentAccount(
          Account(
              id: 'cash',
              name: 'Compte de test',
              balance: '50',
              cashBalanceCents: 5000,
              currency: 'EUR',
              accountType: 'crypto',
              balanceDate: date),
          []),
    ];
  }

  @override
  Future<PortfolioReport> report(List<InvestmentAccount> wallets, String token,
      DateTime? start, DateTime end,
      {bool Function()? cancelled}) async {
    await ready.future;
    final report = PortfolioReport();
    final before = date.subtract(const Duration(days: 2));
    const investment = (account: 'demo', currency: 'EUR');
    const cash = (account: 'cash', currency: 'EUR');
    report.cryptoInvested[investment] = [
      ReturnDay(before, 145000, 147000),
      ReturnDay(yesterday, 147000, 148000),
    ];
    report.cryptoInvested[cash] = [
      for (final day in [before, yesterday, date]) ReturnDay(day, 0, 0),
    ];
    report.wallets[investment] = [
      ReturnDay(before, 145600, 147600),
      ReturnDay(yesterday, 147600, 148600),
    ];
    report.wallets[cash] = [
      for (final day in [before, yesterday, date]) ReturnDay(day, 5000, 5000),
    ];
    return report;
  }
}

Future<void> _toggleCash(WidgetTester tester) async {
  final toggle = find.byType(Switch);
  await tester.ensureVisible(toggle);
  await tester.tap(toggle);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

Future<void> _choosePerformanceFilter(
    WidgetTester tester, String field, String choice) async {
  final trigger = find.byTooltip(field);
  await tester.ensureVisible(trigger);
  await tester.tap(trigger);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(CheckedPopupMenuItem<String>, choice));
  await tester.pumpAndSettle();
}

Future<void> _chooseExtraPeriod(WidgetTester tester, String choice) async {
  final trigger = find.byTooltip('Autres périodes');
  await tester.ensureVisible(trigger);
  await tester.tap(trigger);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(CheckedPopupMenuItem<int>, choice));
  await tester.pumpAndSettle();
}

Future<void> _choosePeriodShortcut(WidgetTester tester, String choice) async {
  final periods = find.byType(SureChartPeriods<int>);
  final shortcut = find.descendant(of: periods, matching: find.text(choice));
  await tester.ensureVisible(shortcut);
  await tester.tap(shortcut);
  await tester.pumpAndSettle();
}

Future<void> _pumpInvestments(
    WidgetTester tester, InvestmentsService service) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await loadPreviewFonts(tester);
  SharedPreferences.setMockInitialValues({});
  await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>(create: (_) => _Auth()),
        ChangeNotifierProvider<PrivacyProvider>(
            create: (_) => PrivacyProvider(initialHidden: false))
      ],
      child: MaterialApp(
          locale: const Locale('fr'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: SureTheme.light.copyWith(platform: TargetPlatform.iOS),
          home: InvestmentsScreen(service: service))));
  await tester.pumpAndSettle();
}

void main() {
  test('position quantities stay legible from dust to large balances', () {
    expect(displayPositionQuantity(457, 'fr'), '457');
    expect(displayPositionQuantity(0.02605925, 'fr'), '0,02606');
    expect(displayPositionQuantity(0.000000012345, 'fr'), '1,235E-8');
    expect(displayPositionQuantity(1500000, 'fr'), startsWith('1,5'));
    expect(displayPositionQuantity(1500000, 'fr'), endsWith('M'));
  });

  test('every English message has a French catalog entry', () {
    Set<String> keys(String lang) =>
        (jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync()) as Map)
            .keys
            .cast<String>()
            .where((s) => !s.startsWith('@'))
            .toSet();
    expect(keys('en').difference(keys('fr')), isEmpty);
  });

  testWidgets('empty balance days remain identifiable in the details sheet',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await loadPreviewFonts(tester);
    final first = DateTime.utc(2026, 11, 15);
    final origin = DateTime.utc(2026, 12, 12);
    final dates = List.generate(30, (i) => first.add(Duration(days: i)));
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('fr'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: SureTheme.light,
      builder: (context, child) =>
          RepaintBoundary(key: const Key('frame'), child: child!),
      home: Scaffold(body: Align(alignment: Alignment.bottomCenter,
        child: PortfolioHistorySheet(
          start: first, end: dates.last, plotted: dates.toSet(), partial: const {},
          wallets: [(name:'Portefeuille démo',days:[
            for (final day in dates)
              ReturnDay(day,0,0,zeroFrom:day.isAfter(origin)?origin:null),
          ])],
          currency:'EUR',metric:'Rendement',includeCash:false,details:const [],
        ),
      )),
    ));
    await tester.pumpAndSettle();
    expect(find.text('28 j complets'), findsOneWidget);
    expect(find.text('2 j avec report'), findsOneWidget);
    expect(find.textContaining('Dernier relevé le 12 déc.'), findsOneWidget);
    await capture(tester, 'details-390');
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
    expect(find.text('Valeur initiale + apports nets'), findsNothing);
    await tester.pumpWidget(screen(true));
    await tester.pumpAndSettle();
    expect(find.text('Performance indisponible'), findsOneWidget);
    expect(find.byKey(const ValueKey('portfolio-plot')), findsNothing);
  });
  testWidgets(
      'a partial report dates the last known return separately from the market value',
      (tester) async {
    final points = PeriodReturn([
      ReturnDay(DateTime.utc(2026, 11, 28), 100000, 110000),
      ReturnDay(DateTime.utc(2026, 11, 29), 110000, 160000, inflow: 50000),
      ReturnDay(DateTime.utc(2026, 11, 30), 160000, 171000, verified: false)
    ]).points;
    Widget chart(bool rate, List<ReturnPoint> series) => MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
            body: PortfolioCurve(
                points: series,
                rate: rate,
                currency: 'EUR',
                scale: 100,
                locale: 'fr')));
    await tester.pumpWidget(chart(false, points));
    await tester.pumpAndSettle();
    expect(
        find.text('Dernière référence vérifiée au 29 nov. 2026'), findsNothing);
    expect(find.text('30 nov. 2026'), findsOneWidget);
    expect(points[1].capital, 150000);
    await tester.pumpWidget(chart(true, points));
    await tester.pumpAndSettle();
    expect(find.text('29 nov. 2026'), findsOneWidget);
    expect(find.text('30 nov. 2026'), findsNothing);
    expect(points[1].rate, closeTo(.10, 1e-10));
    final one = [points.first, points.last];
    await tester.pumpWidget(chart(true, one));
    await tester.pumpAndSettle();
    expect(find.text('1 jour vérifié'), findsOneWidget);
    expect(find.text('28 nov. 2026'), findsOneWidget);
    expect(find.byKey(const ValueKey('portfolio-plot')), findsNothing);
  });
  testWidgets(
      'an unavailable portfolio can be retried from the shared error state',
      (tester) async {
    final service = _RetryFixture();
    addTearDown(service.close);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await loadPreviewFonts(tester);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => _Auth()),
          ChangeNotifierProvider<PrivacyProvider>(
              create: (_) => PrivacyProvider(initialHidden: false))
        ],
        child: MaterialApp(
            locale: const Locale('fr'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            theme: SureTheme.light.copyWith(platform: TargetPlatform.iOS),
            builder: (context, child) =>
                RepaintBoundary(key: const Key('frame'), child: child!),
            home: InvestmentsScreen(service: service))));
    await tester.pump();
    expect(find.byType(SureLoading), findsOneWidget);
    service.initial.completeError(StateError('offline'));
    await tester.pumpAndSettle();
    expect(find.byType(SureStatus), findsOneWidget);
    expect(find.text('Chargement impossible'), findsOneWidget);
    expect(find.text('Actualisation impossible'), findsNothing);
    await capture(tester, 'erreur-investissements-390');
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(service.requests, 2);
    expect(find.text('ALP'), findsOneWidget);
  });

  testWidgets('unavailable performance is explained once, not on every position',
      (tester) async {
    final service = _UnavailableFixtures();
    addTearDown(service.close);
    await _pumpInvestments(tester, service);

    expect(find.text('Performance indisponible'), findsOneWidget);
    final totalCard = find.ancestor(
        of: find.text('Valeur des positions · EUR'),
        matching: find.byType(SureCard));
    expect(
        find.descendant(
            of: totalCard, matching: find.text('Performance indisponible')),
        findsOneWidget);
    expect(find.text('—'), findsNWidgets(2));
  });

  testWidgets('iOS pull stays visible until investment history is ready',
      (tester) async {
    final service = _DelayedHistoryFixture();
    addTearDown(service.close);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>(create: (_) => _Auth()),
        ChangeNotifierProvider<PrivacyProvider>(
            create: (_) => PrivacyProvider(initialHidden: false)),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: SureTheme.light.copyWith(platform: TargetPlatform.iOS),
        home: InvestmentsScreen(service: service),
      ),
    ));
    await tester.pumpAndSettle();
    expect(service.historyRequests, 1);
    final spinner = find.descendant(
        of: find.byType(CupertinoSliverRefreshControl),
        matching: find.byType(CupertinoActivityIndicator));

    await tester.timedDragFrom(tester.getCenter(find.text('ALP')),
        const Offset(0, 360), const Duration(milliseconds: 650));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(seconds: 1));

    expect(service.historyRequests, 2);
    expect(find.text('ALP'), findsOneWidget);
    expect(spinner, findsOneWidget);
    service.resume.complete();
    await tester.pumpAndSettle();
    expect(spinner, findsNothing);
    expect(find.text('ALP'), findsOneWidget);
  });
  testWidgets(
      'estimated performance includes earlier wallets with or without cash',
      (tester) async {
    final service = _PartialFixtures();
    addTearDown(service.close);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await loadPreviewFonts(tester);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => _Auth()),
          ChangeNotifierProvider<PrivacyProvider>(
              create: (_) => PrivacyProvider(initialHidden: false))
        ],
        child: MaterialApp(
            locale: const Locale('fr'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            theme: SureTheme.light.copyWith(platform: TargetPlatform.iOS),
            builder: (context, child) =>
                RepaintBoundary(key: const Key('frame'), child: child!),
            home: InvestmentsScreen(service: service))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Performance').first);
    await tester.pumpAndSettle();
    final valueChart = tester.widget<SureTimeSeriesChart>(
        find.byType(SureTimeSeriesChart));
    expect(valueChart.partialDateLabels, isNotEmpty);
    expect(valueChart.partialDateLabels, contains(service.date));
    expect(find.textContaining('Données partielles'), findsNothing);
    final details = find.byKey(const ValueKey('portfolio-history-details'));
    final coverage = find.textContaining('Historique · 5/');
    expect(coverage, findsNothing);
    expect(find.text('Historique partiel'), findsNothing);
    expect(find.textContaining('Mouvements à vérifier'), findsNothing);

    Future<void> openDetails() async {
      await tester.ensureVisible(details);
      await tester.tap(details);
      await tester.pumpAndSettle();
    }

    Future<void> closeDetails() async {
      Navigator.of(tester.element(details)).pop();
      await tester.pumpAndSettle();
    }

    await openDetails();
    expect(coverage, findsOneWidget);
    expect(find.textContaining('Compte récent · Relevé manquant'), findsOneWidget);
    expect(find.textContaining('Compte récent · Mouvements à vérifier'),
        findsOneWidget);
    await closeDetails();
    await tester.ensureVisible(find.text('Rendement').first);
    await tester.tap(find.text('Rendement').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('3M'));
    await tester.tap(find.text('3M'));
    await tester.pumpAndSettle();
    await capture(tester, 'historique-partiel-390');
    final estimated = tester.widget<SureTimeSeriesChart>(
        find.byType(SureTimeSeriesChart));
    final chart = find.byType(SureTimeSeriesChart);
    expect(
        find.descendant(of: chart, matching: find.text('Estimé')), findsNothing);
    expect(estimated.hideDefaultDate, isTrue);
    expect(estimated.showEstimatedGaps, isFalse);
    expect(estimated.partialDateLabels, contains(service.date));
    expect(estimated.partialDateLabels, contains(service.date.add(const Duration(days: 4))));
    expect(estimated.points.skip(1).map((point) => point.date), [
      service.date,
      service.date.add(const Duration(days: 1)),
      service.date.add(const Duration(days: 2)),
      service.date.add(const Duration(days: 4)),
    ]);
    expect(estimated.end!.difference(estimated.start!).inDays,
        inInclusiveRange(89, 92));
    expect(find.byKey(const ValueKey('portfolio-plot')), findsOneWidget);
    expect(find.text('1 jour vérifié'), findsNothing);
    expect(find.textContaining('Jours rapprochés uniquement'), findsNothing);

    await _toggleCash(tester);
    await tester.pumpAndSettle();
    final positionsReturn = tester.widget<SureTimeSeriesChart>(chart);
    expect(
        find.descendant(of: chart, matching: find.text('Estimé')), findsNothing);
    expect(positionsReturn.showEstimatedGaps, isFalse);
    expect(positionsReturn.points.skip(1).map((point) => point.date), [
      service.date,
      service.date.add(const Duration(days: 1)),
      service.date.add(const Duration(days: 2)),
      service.date.add(const Duration(days: 4)),
    ]);
    await openDetails();
    expect(find.textContaining('Historique · 4/'), findsOneWidget);
    expect(find.textContaining('Chaque portefeuille est inclus'), findsOneWidget);
    await closeDetails();
    await _toggleCash(tester);
    await tester.pumpAndSettle();

    await _choosePerformanceFilter(tester, 'Portefeuille', 'Portefeuille démo');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('portfolio-plot')), findsOneWidget);
    await openDetails();
    expect(coverage, findsOneWidget);
    expect(find.textContaining('Mouvements à vérifier'), findsNothing);
    await closeDetails();
    await _choosePerformanceFilter(tester, 'Type de compte', 'Crypto');
    await tester.pumpAndSettle();
    await openDetails();
    expect(find.textContaining('Historique · 2/'), findsOneWidget);
    await closeDetails();
    await tester.tap(find.text('Valeur').first);
    await tester.pumpAndSettle();
    PortfolioCurve curve() =>
        tester.widget<PortfolioCurve>(find.byType(PortfolioCurve));
    expect(curve().points.last.day.close, 1600);
    expect(curve().valueLabel, 'Valeur du portefeuille');
    expect(find.textContaining('Dont liquidités au'), findsOneWidget);
    await _toggleCash(tester);
    await tester.pumpAndSettle();
    expect(curve().points.last.day.close, 1000);
    expect(curve().valueLabel, 'Valeur des positions');
    expect(find.textContaining('Dont liquidités au'), findsNothing);
    await _toggleCash(tester);
    await tester.pumpAndSettle();
    expect(curve().points.last.day.close, 1600);
    await _choosePerformanceFilter(tester, 'Type de compte', 'Placement');
    await tester.pumpAndSettle();
    await openDetails();
    expect(coverage, findsOneWidget);
  });

  testWidgets('the crypto group dates its estimate and keeps the badge compact',
      (tester) async {
    final service = _PartialFixtures(accountType: 'crypto');
    addTearDown(service.close);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await loadPreviewFonts(tester);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => _Auth()),
          ChangeNotifierProvider<PrivacyProvider>(
              create: (_) => PrivacyProvider(initialHidden: false)),
        ],
        child: MaterialApp(
            locale: const Locale('fr'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            theme: SureTheme.dark.copyWith(platform: TargetPlatform.iOS),
            home: InvestmentsScreen(service: service))));
    await tester.pumpAndSettle();

    Future<void> choice(String current, String next) async {
      await tester.tap(find.byTooltip(current));
      await tester.pumpAndSettle();
      await tester.tap(find.byWidgetPredicate(
          (w) => w is CheckedPopupMenuItem && w.child is Text &&
              (w.child as Text).data == next));
      await tester.pumpAndSettle();
    }

    await choice('Regroupement', 'Par type');
    await _choosePeriodShortcut(tester, '3M');
    final card =
        find.ancestor(of: find.text('Crypto'), matching: find.byType(SureCard));
    final badge =
        find.descendant(of: card, matching: find.byType(SureGainBadge));
    final summary = tester.widget<SureGainBadge>(badge);
    final l = AppLocalizations.of(tester.element(badge));
    final last = service.date.add(const Duration(days: 4));
    final format = service.date.year == last.year
        ? DateFormat.MMMd(l.localeName)
        : DateFormat.yMMMd(l.localeName);
    final dates = '${format.format(service.date)} – ${format.format(last)}';
    expect(find.text(dates), findsNothing);
    expect(find.descendant(of: card, matching: find.text(l.periodGain)),
        findsNothing);
    expect(summary.label, l.chartEstimate);
    expect(summary.amount, isNull);
    expect(summary.percent, isNotNull);
    expect(summary.note, contains(l.performanceObservedAccounts));
    expect(summary.note, contains(dates));
    await tester.longPress(badge);
    await tester.pumpAndSettle();
    expect(find.textContaining(l.performanceObservedAccounts), findsOneWidget);
    expect(find.textContaining(dates), findsOneWidget);
    expect(
        tester.getSize(badge).width, lessThan(tester.getSize(card).width / 2));
  });

  testWidgets('group values and badges align with the trailing chevron',
      (tester) async {
    final service = _Fixtures();
    addTearDown(service.close);
    await _pumpInvestments(tester, service);
    await tester.tap(find.byTooltip('Regroupement'));
    await tester.pumpAndSettle();
    await tester.tap(find.byWidgetPredicate(
      (widget) =>
          widget is CheckedPopupMenuItem &&
          widget.child is Text &&
          (widget.child as Text).data == 'Par portefeuille',
    ));
    await tester.pumpAndSettle();

    final card = find.ancestor(
      of: find.text('Portefeuille démo'),
      matching: find.byType(SureCard),
    );
    final values = find.descendant(
      of: card,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Column &&
            widget.crossAxisAlignment == CrossAxisAlignment.end,
      ),
    );
    expect(values, findsOneWidget);
    final badge = find.descendant(
      of: values,
      matching: find.byType(SureGainBadge),
    );
    final value = find.descendant(of: values, matching: find.byType(Text));
    final chevron = find.descendant(
      of: card,
      matching: find.byIcon(Icons.keyboard_arrow_down),
    );
    final expectedRight = tester.getRect(chevron).left - 5;

    expect(tester.getRect(values).right, closeTo(expectedRight, 0.01));
    expect(tester.getRect(badge).right, closeTo(expectedRight, 0.01));
    expect(tester.getRect(value.first).right, closeTo(expectedRight, 0.01));
  });

  testWidgets('investment tabs align their filter rows at the same height',
      (tester) async {
    final service = _Fixtures();
    addTearDown(service.close);
    await _pumpInvestments(tester, service);

    final selector = find.byWidgetPredicate(
      (widget) => widget is SureSegmentedControl,
    );
    double filterGap(String tooltip) =>
        tester.getRect(find.byTooltip(tooltip)).top -
        tester.getRect(selector.first).bottom;

    final positionsGap = filterGap('Regroupement');
    await tester.tap(find.text('Répartition'));
    await tester.pumpAndSettle();
    final allocationGap = filterGap('Regroupement');
    await tester.tap(find.text('Performance').first);
    await tester.pumpAndSettle();
    final performanceGap = filterGap('Portefeuille');

    // Single SureSpacing.lg (12 pt) gap below the tab selector, without a
    // stacked top SliverPadding.
    expect(positionsGap, inInclusiveRange(12.0, 15.0));
    expect(allocationGap, closeTo(positionsGap, 0.01));
    // Performance's nested controls report a two-point metric difference even
    // though both filter rows use the same structural padding.
    expect(performanceGap, closeTo(positionsGap, 2.01));
  });

  testWidgets('multi-lot details retain wallet rows and tooltip-only period dates',
      (tester) async {
    final service = _MultiLotFixtures();
    addTearDown(service.close);
    await _pumpInvestments(tester, service);
    await tester.tap(find.text('ALP'));
    await tester.pumpAndSettle();

    final detailList = find.byKey(const ValueKey('position-detail-scroll'));
    final l = AppLocalizations.of(tester.element(detailList));
    final badges =
        find.descendant(of: detailList, matching: find.byType(SureGainBadge));
    expect(badges, findsNWidgets(2));
    final unrealized = tester.widget<SureGainBadge>(badges.first);
    final period = tester.widget<SureGainBadge>(badges.last);
    final theme = Theme.of(tester.element(detailList)).textTheme;
    expect(unrealized.style, theme.titleSmall);
    expect(period.style, theme.titleSmall);
    expect(period.note, contains(l.performancePartialReturn));
    expect(find.text(l.unrealized), findsOneWidget);
    expect(find.text(l.periodGain), findsOneWidget);
    expect(find.text('Plus-value sur la période'), findsNothing);
    final periodRow =
        find.ancestor(of: badges.last, matching: find.byType(Wrap)).first;
    final unrealizedRow =
        find.ancestor(of: badges.first, matching: find.byType(Wrap)).first;
    expect(tester.widget<Wrap>(periodRow).spacing,
        tester.widget<Wrap>(unrealizedRow).spacing);
    expect(tester.widget<Wrap>(periodRow).runSpacing,
        tester.widget<Wrap>(unrealizedRow).runSpacing);
    expect(find.descendant(of: periodRow, matching: find.textContaining('oct.')),
        findsNothing);

    final format = DateFormat.MMMd(l.localeName);
    final dates =
        '${format.format(service.date)} – ${format.format(service.date.add(const Duration(days: 4)))}';
    expect(period.note, contains(dates));
    await tester.longPress(badges.last);
    await tester.pumpAndSettle();
    expect(find.textContaining(l.performancePartialReturn), findsOneWidget);
    expect(find.textContaining(dates), findsOneWidget);
    await tester.tapAt(const Offset(1, 1));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    final detailScroll =
        find.descendant(of: detailList, matching: find.byType(Scrollable));
    await tester.scrollUntilVisible(
        find.text('RÉPARTITION (2 PORTEFEUILLES)'), 150,
        scrollable: detailScroll);
    expect(find.text('Portefeuille démo'), findsOneWidget);
    expect(find.text('Second wallet'), findsOneWidget);
  });

  testWidgets(
      'Performance separates the current value from mixed closing dates',
      (tester) async {
    final service = _DatedPortfolio();
    addTearDown(service.close);
    await loadPreviewFonts(tester);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>(create: (_) => _Auth()),
        ChangeNotifierProvider<PrivacyProvider>(
            create: (_) => PrivacyProvider(initialHidden: false)),
      ],
      child: MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: SureTheme.light.copyWith(platform: TargetPlatform.iOS),
        home: RepaintBoundary(
            key: const Key('frame'), child: InvestmentsScreen(service: service)),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final subtotal = find.ancestor(
        of: find.text('Valeur des positions · EUR'),
        matching: find.byType(SureCard));
    final total = tester.widget<Text>(find.descendant(
        of: subtotal, matching: find.byType(Text)).at(1)).data!;
    await tester.tap(find.text('Performance').first);
    await tester.pump();
    await _toggleCash(tester);
    await tester.pump();
    expect(find.text(total), findsOneWidget);
    expect(find.textContaining('Valeur actuelle'), findsNothing);

    service.ready.complete();
    await tester.pumpAndSettle();
    final chart = find.byType(SureTimeSeriesChart);
    SureTimeSeriesChart series() => tester.widget<SureTimeSeriesChart>(chart);
    expect(series().headline?.value, 1520);
    expect(series().points.last.value, 1480);
    expect(series().partialDateLabels.keys, [service.date]);
    final perfBadge = tester.widget<SureGainBadge>(find.byType(SureGainBadge));
    expect(perfBadge.amount, 30);
    expect(perfBadge.note, contains('Jours rapprochés uniquement'));
    expect(find.text('Performance indisponible'), findsNothing);
    final plotFinder = find.byKey(const ValueKey('portfolio-plot'));
    expect(
        find.descendant(of: plotFinder, matching: find.byType(CustomPaint)),
        paints
          ..path(style: PaintingStyle.fill)
          ..path(style: PaintingStyle.stroke)
          ..line(style: PaintingStyle.stroke)
          ..line(style: PaintingStyle.stroke));
    final plot = tester.getRect(plotFinder);
    await tester.tapAt(plot.centerRight - const Offset(2, 0));
    await tester.pumpAndSettle();
    expect(find.textContaining('Valeur actuelle'), findsNothing);
    expect(find.textContaining('Données du '), findsNothing);
    expect(find.textContaining('Données partielles'), findsNothing);
    expect(series().partialDateLabels[service.date], contains('Données du '));

    final details = find.byKey(const ValueKey('portfolio-history-details'));
    await tester.tap(details);
    await tester.pumpAndSettle();
    expect(find.textContaining('Dernier relevé le'), findsOneWidget);
    expect(find.textContaining('Jours rapprochés uniquement'), findsOneWidget);
    expect(
        find.descendant(of: find.byType(BottomSheet),
            matching: find.byType(SureGainBadge)),
        findsNothing);
    expect(find.byType(SureGainBadge), findsNothing);
    Navigator.of(tester.element(details)).pop();
    await tester.pumpAndSettle();

    await _toggleCash(tester);
    await tester.pumpAndSettle();
    expect(series().headline?.value, 1576);
    expect(series().points.last.value, 1536);
    expect(series().headline?.caption, ' ');
    expect(find.textContaining('Liquidités partielles'), findsNothing);
    expect(series().lastValueGuide, isNull);

    await tester.tap(find.text('Rendement').first);
    await tester.pumpAndSettle();
    for (final withCash in [true, false]) {
      if (!withCash) {
        await _toggleCash(tester);
        await tester.pumpAndSettle();
      }
      expect(series().lastValueGuide?.through, service.date);
      expect(series().points.last.date, service.yesterday);
      expect(series().points.any((p) => p.date == service.date), isFalse);
      expect(series().points.last.value,
          closeTo(3000 / (withCash ? 150600 : 145000), 1e-10));
      expect(find.descendant(of: plotFinder, matching: find.byType(CustomPaint)),
          paints
            ..path(style: PaintingStyle.fill)
            ..path(style: PaintingStyle.stroke)
            ..line(style: PaintingStyle.stroke));
      await tester.tap(details);
      await tester.pumpAndSettle();
      expect(find.textContaining('le dernier rendement connu'), findsOneWidget);
      Navigator.of(tester.element(details)).pop();
      await tester.pumpAndSettle();
    }
    await capture(tester, 'rendement-report-390');
    final end = tester.getRect(plotFinder).centerRight - const Offset(1, 0);
    await tester.tapAt(end);
    await tester.pumpAndSettle();
    expect(find.text(DateFormat.yMMMd('fr').format(service.yesterday)),
        findsOneWidget);
    expect(find.text(DateFormat.yMMMd('fr').format(service.date)), findsNothing);

    await tester.tap(find.text('Répartition'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(CashFlowDonutChart),
        matching: find.textContaining('Liquidités exclues · 56,00'),
      ),
      findsOneWidget,
    );
  });
  testWidgets('non-alert concentration keeps the compact Top 1 and Top 3 KPIs',
      (tester) async {
    final service = _BalancedFixtures();
    addTearDown(service.close);
    await _pumpInvestments(tester, service);
    await tester.tap(find.text('Répartition'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Concentration'));
    await tester.pumpAndSettle();

    final card = find.ancestor(
        of: find.text('Concentration'), matching: find.byType(SureCard));
    expect(
        find.descendant(of: card, matching: find.textContaining('Top 1 (ALP)')),
        findsOneWidget);
    expect(find.descendant(of: card, matching: find.textContaining('Top 3')),
        findsOneWidget);
    expect(find.descendant(of: card, matching: find.textContaining('représente')),
        findsNothing);
    expect(
        find.descendant(
            of: card, matching: find.byIcon(Icons.warning_amber_rounded)),
        findsNothing);
  });

  testWidgets('civil-year section only appears for multiple calendar years',
      (tester) async {
    final service = _MultiYearFixtures();
    addTearDown(service.close);
    await _pumpInvestments(tester, service);
    await tester.tap(find.text('Performance').first);
    await tester.pumpAndSettle();
    final l = AppLocalizations.of(tester.element(find.byType(InvestmentsScreen)));
    final format = DateFormat.yMMMd(l.localeName);
    final currentYearRange =
        '${format.format(service.date)} – ${format.format(service.date.add(const Duration(days: 4)))}';
    final historical = DateTime.utc(2025, 12, 31);
    final historicalRange =
        '${format.format(historical)} – ${format.format(historical)}';

    await _choosePeriodShortcut(tester, 'Janv.');
    expect(find.text('Années civiles'), findsNothing);
    expect(find.text(currentYearRange), findsNothing);
    expect(find.text(historicalRange), findsNothing);
    await _chooseExtraPeriod(tester, 'Tout');
    expect(find.text('Années civiles'), findsOneWidget);
    expect(find.text(currentYearRange), findsOneWidget);
    expect(find.text(historicalRange), findsOneWidget);
  });

  testWidgets('custom quote range is not duplicated around a rendered chart',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final service = _Fixtures();
    addTearDown(service.close);
    final today = dayOf(DateTime.now());
    final range = DateTimeRange(
        start: today.subtract(const Duration(days: 29)), end: today);

    Widget panel(InvestmentsService source, DateTimeRange dates) => MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: SureTheme.light,
        home: Scaffold(
            body: PositionMarketPanel(
                securityId: 'ALP',
                currency: 'EUR',
                service: source.securityMarket,
                accessToken: () async => 'fixture',
                hidden: false,
                range: dates,
                selectedDays: null,
                onRangeChanged: (_, __) {})));

    await tester.pumpWidget(panel(service, range));
    await tester.pumpAndSettle();
    final chart = find.byType(SureTimeSeriesChart);
    final l = AppLocalizations.of(tester.element(chart));
    final fullDate = DateFormat.yMMMd(l.localeName);
    String rangeText(DateTimeRange dates) =>
        '${fullDate.format(dates.start)} – ${fullDate.format(dates.end)}';
    expect(find.byKey(const ValueKey('position-price-plot')), findsOneWidget);
    expect(find.text(rangeText(range)), findsNothing);
    expect(find.text(l.positionPriceLow), findsNothing);
    expect(find.text(l.positionPriceHigh), findsNothing);
    final tick = range.start.year == range.end.year
        ? DateFormat.MMMd(l.localeName)
        : fullDate;
    expect(find.text(tick.format(range.start)), findsOneWidget);
    expect(find.text(tick.format(range.end)), findsOneWidget);

    final empty = DateTimeRange(
        start: DateTime.utc(2001), end: DateTime.utc(2001, 1, 30));
    final emptyService = InvestmentsService(
        client: MockClient((_) async => http.Response(
            jsonEncode({'security_prices': <Map<String, dynamic>>[]}), 200)),
        cache: CacheRepository(persistence: MemoryCachePersistence()));
    addTearDown(emptyService.close);
    await tester.pumpWidget(panel(emptyService, empty));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('position-price-plot')), findsNothing);
    expect(find.text(rangeText(empty)), findsOneWidget);
    expect(find.text(l.positionNoQuotes), findsOneWidget);

    final failedService = InvestmentsService(
        client: MockClient((_) async => http.Response('{}', 500)),
        cache: CacheRepository(persistence: MemoryCachePersistence()));
    addTearDown(failedService.close);
    await tester.pumpWidget(panel(failedService, range));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('position-price-plot')), findsNothing);
    expect(find.text(rangeText(range)), findsOneWidget);
    expect(find.text(l.positionQuotesLoadFailed), findsOneWidget);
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
      final fixtures = _Fixtures(completeOneMonth: true);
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
      final alphaTile = find
          .ancestor(of: find.text('ALP'), matching: find.byType(SureCard))
          .first;
      expect(find.descendant(of: alphaTile, matching: find.text('10')),
          findsOneWidget);
      const fullName =
          'Fonds indiciel international à capitalisation et réplication physique';
      expect(find.text(fullName), findsNothing);
      final totalCard = find.ancestor(
          of: find.text('Valeur des positions · EUR'),
          matching: find.byType(SureCard));
      final period = find.descendant(
          of: totalCard,
          matching: find.byKey(const ValueKey('position-return-dates')));
      final info = find.descendant(
          of: totalCard, matching: find.byIcon(Icons.info_outline));
      expect(info, findsNothing);
      expect(find.textContaining('Période · '), findsNothing);
      expect(period, findsOneWidget);
      final monthLabel = tester.widget<Text>(period).data;
      expect(find.descendant(
          of: totalCard, matching: find.textContaining('Données du ')), findsNothing);
      final quote = find.descendant(
          of: alphaTile, matching: find.textContaining('Cours au '));
      final quoteText = tester.widget<Text>(quote).data;
      expect(quoteText, contains(DateFormat.MMMd('fr').format(
          fixtures.date.subtract(const Duration(days: 3)))));
      final totalReturn =
          find.descendant(of: totalCard, matching: find.byType(SureGainBadge));
      final gain = tester.widget<SureGainBadge>(totalReturn);
      expect(gain.amount, 60);
      expect(gain.percent, closeTo(60 / 1460, 1e-10));
      expect(gain.hidden, isFalse);
      await privacy.toggle();
      await tester.pumpAndSettle();
      expect(tester.widget<SureGainBadge>(totalReturn).hidden, isTrue);
      await privacy.toggle();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      Finder tab(String label) {
        final visible = find.text(label);
        return visible.evaluate().isNotEmpty ? visible.first : find.byTooltip(label);
      }

      final tabCenters = ['Positions', 'Répartition', 'Performance']
          .map((label) => tester.getCenter(tab(label)).dy);
      expect(tabCenters.toSet(), hasLength(1));
      final sortButton = find.ancestor(
        of: find.byTooltip('Tri'),
        matching: find.byType(PopupMenuButton<int>),
      );
      expect(tester.getRect(sortButton).right, tester.getRect(totalCard).right);
      await capture(tester, 'positions-${width.toInt()}');
      Future<void> choice(String title, String next) async {
        final page = find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;
        tester.state<ScrollableState>(page).position.jumpTo(0);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip(title));
        await tester.pumpAndSettle();
        await tester.tap(find.byWidgetPredicate((w) =>
            w is CheckedPopupMenuItem &&
            w.child is Text &&
            (w.child as Text).data == next));
        await tester.pumpAndSettle();
      }

      await choice('Regroupement', 'Par portefeuille');
      expect(find.text('Portefeuille démo'), findsOneWidget);
      final walletCard = find.ancestor(
          of: find.text('Portefeuille démo'), matching: find.byType(SureCard));
      expect(
          find.descendant(of: walletCard, matching: find.text('Gain sur la période')),
          findsNothing);
      final groupDates =
          '${DateFormat.MMMd('fr').format(fixtures.date)} – ${DateFormat.MMMd('fr').format(fixtures.date.add(const Duration(days: 4)))}';
      expect(find.descendant(of: walletCard, matching: find.text(groupDates)),
          findsNothing);
      await tester.tap(find.text('Portefeuille démo'));
      await tester.pumpAndSettle();
      expect(find.text('NOVA'), findsOneWidget);
      await choice('Regroupement', 'Par titre');
      await choice('Tri', 'Rendement');
      expect(find.byTooltip('Période'), findsNothing);
      await _chooseExtraPeriod(tester, 'Tout');
      expect(period, findsNothing);
      expect(info, findsNothing);
      final unrealized = tester.widget<SureGainBadge>(totalReturn);
      expect(unrealized.amount, 70);
      expect(unrealized.percent, closeTo(70 / 1450, 1e-10));
      await _choosePeriodShortcut(tester, '1M');
      expect(tester.widget<SureGainBadge>(totalReturn).note, isNull);
      await _choosePeriodShortcut(tester, '3M');
      expect(tester.widget<Text>(period).data, isNot(monthLabel));
      expect(tester.widget<Text>(quote).data, quoteText);
      final partialTotal = tester.widget<SureGainBadge>(totalReturn);
      expect(partialTotal.amount, 60);
      expect(partialTotal.note, isNull);
      expect(find.descendant(
          of: totalCard,
          matching: find.textContaining('Jours rapprochés uniquement')), findsNothing);
      expect(tester.widget<Text>(period).data, '5 oct. – 9 oct. 2026');
      expect(info, findsOneWidget);
      await tester.ensureVisible(info);
      await tester.tap(info);
      await tester.pumpAndSettle();
      expect(find.textContaining('Les données ne couvrent pas'), findsOneWidget);
      await tester.tap(find.text('Fermer'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      await _chooseExtraPeriod(tester, 'Dates libres');
      expect(find.byType(DateRangePickerDialog), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('ALP'));
      await tester.pumpAndSettle();
      expect(find.text(fullName), findsOneWidget);
      expect(find.text('PRU'), findsOneWidget);
      expect(find.byType(DraggableScrollableSheet), findsNothing);
      await capture(tester, 'detail-${width.toInt()}');
      final detailList = find.byKey(const ValueKey('position-detail-scroll'));
      final detailScroll = find.descendant(
          of: detailList, matching: find.byType(Scrollable));
      final priceChart = find.ancestor(
          of: find.byKey(const ValueKey('position-price-plot')),
          matching: find.byType(SureTimeSeriesChart));
      await tester.scrollUntilVisible(priceChart, 180, scrollable: detailScroll);
      expect(tester.widget<SureTimeSeriesChart>(priceChart).points
          .map((point) => point.value), [80, 92, 103]);
      final monthlyChart = tester.widget<SureTimeSeriesChart>(priceChart);
      expect(monthlyChart.end!.difference(monthlyChart.start!).inDays, 29);
      tester.state<ScrollableState>(detailScroll).position.jumpTo(0);
      await tester.pumpAndSettle();
      final detailBadges =
          find.descendant(of: detailList, matching: find.byType(SureGainBadge));
      expect(detailBadges, findsNWidgets(2));
      final positionBadge = detailBadges.last;
      final detailTheme = Theme.of(tester.element(detailList)).textTheme;
      expect(tester.widget<SureGainBadge>(detailBadges.first).style,
          detailTheme.titleSmall);
      expect(tester.widget<SureGainBadge>(positionBadge).style,
          detailTheme.titleSmall);
      expect(tester.widget<SureGainBadge>(positionBadge).amount, 70);
      expect(tester.widget<SureGainBadge>(positionBadge).note, isNull);
      expect(find.text('Gain sur la période'), findsOneWidget);
      expect(find.text('Plus-value sur la période'), findsNothing);
      final periodRow = find
          .ancestor(of: positionBadge, matching: find.byType(Wrap))
          .first;
      expect(find.descendant(of: periodRow, matching: find.textContaining('oct.')),
          findsNothing);
      await tester.scrollUntilVisible(find.text('7J'), 120,
          scrollable: detailScroll);
      await tester.pumpAndSettle();
      await tester.tap(find.text('7J'));
      await tester.pumpAndSettle();
      expect(tester.widget<SureTimeSeriesChart>(priceChart).points
          .map((point) => point.value), [92, 103]);
      final weeklyChart = tester.widget<SureTimeSeriesChart>(priceChart);
      expect(weeklyChart.end!.difference(weeklyChart.start!).inDays, 6);
      tester.state<ScrollableState>(detailScroll).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(tester.widget<SureGainBadge>(positionBadge).amount, 35);
      await tester.scrollUntilVisible(find.byTooltip('Dates libres'), 120,
          scrollable: detailScroll);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Dates libres'));
      await tester.pumpAndSettle();
      expect(find.byType(DateRangePickerDialog), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.visibility_outlined));
      await tester.pumpAndSettle();
      expect(priceChart, findsNothing);
      await tester.tap(find.byIcon(Icons.visibility_off_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Plus bas de la période'), findsNothing);
      expect(find.text('Plus haut de la période'), findsNothing);
      await tester.scrollUntilVisible(find.text('Bourse démo'), 150,
          scrollable: detailScroll);
      await tester.scrollUntilVisible(find.text('Achat récent'), 140,
          scrollable: detailScroll);
      expect(find.text('Détails avancés & opérations'), findsNothing);
      expect(find.text('Achat test'), findsNothing);
      expect(find.textContaining('Frais d’opération · 0,75'), findsOneWidget);
      final detailPosition = tester.state<ScrollableState>(detailScroll).position;
      detailPosition.jumpTo(detailPosition.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(find.text('PORTEFEUILLE DÉMO'), findsNothing);
      expect(find.textContaining('RÉPARTITION ('), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(tab('Répartition'));
      await tester.pumpAndSettle();
      expect(find.text('Répartition cible'), findsNothing);
      final allocationChart = find.byType(CashFlowDonutChart);
      expect(tester.getSize(allocationChart).width, greaterThan(210));
      expect(
        find.descendant(
          of: allocationChart,
          matching: find.text('Valeur des positions'),
        ),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text('Concentration'));
      await tester.pumpAndSettle();
      final concentration = find.ancestor(
          of: find.text('Concentration'), matching: find.byType(SureCard));
      expect(
          find.descendant(
              of: concentration, matching: find.textContaining('ALP représente')),
          findsOneWidget);
      expect(find.descendant(of: concentration, matching: find.textContaining('Top 1')),
          findsNothing);
      expect(
          find.descendant(
              of: concentration, matching: find.byIcon(Icons.warning_amber_rounded)),
          findsOneWidget);
      await tester.ensureVisible(find.text('Smart DCA'));
      await tester.tap(find.text('Smart DCA'));
      await tester.pumpAndSettle();
      expect(find.text('Répartition cible'), findsOneWidget);
      final alpha = find.byKey(const ValueKey('ALP'));
      final nova = find.byKey(const ValueKey('NOVA'));
      Finder slider(Finder row) =>
          find.descendant(of: row, matching: find.byType(Slider));
      final save = find.widgetWithText(FilledButton, 'Enregistrer');
      expect(save, findsNothing);
      await tester.tap(find.text('Reprendre les poids actuels'));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
      expect(tester.widget<Slider>(slider(alpha)).value, 67.11);
      expect(tester.widget<Slider>(slider(nova)).value, 32.89);
      tester.widget<Slider>(slider(alpha)).onChanged!(80);
      await tester.pumpAndSettle();
      expect(find.textContaining('Retire'), findsOneWidget);
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      tester.widget<Slider>(slider(alpha)).onChanged!(60);
      await tester.pumpAndSettle();
      expect(find.textContaining('à répartir'), findsOneWidget);
      final draftChart =
          tester.widget<CashFlowDonutChart>(find.byType(CashFlowDonutChart));
      expect(
          draftChart.segments.map((slice) => slice.value), [6000, 3289, 711]);
      await capture(tester, 'repartition-cible-${width.toInt()}');
      final editNova = find.descendant(
          of: nova, matching: find.byWidgetPredicate((w) => w is TextButton));
      await tester.ensureVisible(editNova);
      await tester.tap(editNova);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '40,00');
      await tester.tap(
          find.descendant(of: find.byType(AlertDialog), matching: save));
      await tester.pumpAndSettle();
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'Plan de test');
      await tester
          .tap(find.descendant(of: find.byType(AlertDialog), matching: save));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Actions du scénario'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Définir comme actif'));
      await tester.pumpAndSettle();
      expect(find.text('Plan de test'), findsOneWidget);
      expect(save, findsNothing);
      await tester.tap(find.byTooltip('Scénario'));
      await tester.pumpAndSettle();
      expect(find.text('Plan de test · Actif'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Rééquilibrage Smart DCA'), findsOneWidget);
      expect(find.textContaining('Simule les achats ou ventes'), findsNothing);
      expect(find.text('Achats seuls'), findsOneWidget);
      expect(find.text('Achats et ventes'), findsOneWidget);
      final contribution = find.byType(TextFormField);
      expect(contribution, findsOneWidget);
      await tester.enterText(contribution, '100');
      await tester.pumpAndSettle();
      expect(find.textContaining('+100,00'), findsOneWidget);
      await tester.enterText(contribution, '');
      await tester.pumpAndSettle();
      expect(find.textContaining('+100,00'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      if (find.byTooltip('Type de compte').evaluate().isNotEmpty) {
        await choice('Type de compte', 'Crypto');
        expect(find.byType(CashFlowDonutChart), findsNothing);
        await choice('Type de compte', 'Tout');
      }
      final donut = find.byType(CashFlowDonutChart);
      expect(find.text(fullName), findsNothing);
      await tester.ensureVisible(find.text('ALP'));
      await tester.tap(find.text('ALP'));
      await tester.pumpAndSettle();
      expect(find.text(fullName), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(tester.widget<CashFlowDonutChart>(donut).selectedIndex, isNull);
      await tester.ensureVisible(donut);
      final center = tester.getCenter(donut);
      final ring = tester.widget<CashFlowDonutChart>(donut);
      await tester.tapAt(center + Offset((ring.size - ring.strokeWidth) / 2, 0));
      await tester.pumpAndSettle();
      expect(find.text(fullName), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await capture(tester, 'allocation-${width.toInt()}');
      await choice('Regroupement', 'Par type');
      expect(find.byType(CashFlowDonutChart), findsOneWidget);
      await tester.tap(find.text('Smart DCA'));
      await tester.pumpAndSettle();
      expect(find.text('Objectifs de répartition'), findsOneWidget);
      expect(find.byType(TextFormField), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await choice('Regroupement', 'Par titre');
      expect(find.text('Smart DCA'), findsOneWidget);
      await choice('Regroupement', 'Par portefeuille');
      await tester.ensureVisible(find.text('Portefeuille démo'));
      await tester.tap(find.text('Portefeuille démo'));
      await tester.pumpAndSettle();
      expect(find.text('ALP'), findsOneWidget);
      expect(find.text(fullName), findsNothing);
      await tester.tap(find.text('ALP'));
      await tester.pumpAndSettle();
      expect(find.text(fullName), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await choice('Regroupement', 'Par titre');
      await tester.tap(tab('Performance'));
      await tester.pumpAndSettle();
      final portfolioFilter = find.byTooltip('Portefeuille');
      final typeFilter = find.byTooltip('Type de compte');
      expect(portfolioFilter.hitTestable(), findsOneWidget);
      expect(find.text('Tous'), findsOneWidget);
      for (final label in ['Tous', 'Type']) {
        final trigger = find.text(label);
        expect(tester.widget<Text>(trigger).style!.fontSize,
            Theme.of(tester.element(trigger)).textTheme.labelLarge!.fontSize);
        expect(tester.renderObject<RenderParagraph>(trigger).didExceedMaxLines,
            isFalse);
        expect(tester.getRect(trigger).right,
            lessThan(tester.getRect(find.byType(Switch)).left));
      }
      expect(tester.getCenter(portfolioFilter).dy, tester.getCenter(find.byType(Switch)).dy);
      expect(typeFilter.hitTestable(), findsOneWidget);
      expect(tester.getCenter(portfolioFilter).dy,
          tester.getCenter(typeFilter).dy);
      expect(find.byType(Switch), findsOneWidget);
      final ranges = find.byType(SureChartPeriods<int>);
      await tester.scrollUntilVisible(
        ranges,
        160,
        scrollable: find.descendant(
          of: find.byType(SureRefreshScrollView),
          matching: find.byType(Scrollable),
        ).first,
      );
      final firstDay = find.descendant(of: ranges, matching: find.text('Jour'));
      final calendar = find.descendant(
          of: ranges, matching: find.byTooltip('Autres périodes'));
      expect(tester.getCenter(firstDay).dy, tester.getCenter(calendar).dy);
      expect(tester.getSize(ranges).height, greaterThanOrEqualTo(44));
      final plot = find.byKey(const ValueKey('portfolio-plot'));
      await tester.ensureVisible(plot);
      final rect = tester.getRect(plot);
      await tester.tapAt(rect.centerLeft + const Offset(1, 0));
      await tester.pumpAndSettle();
      expect(find.text('À l’ouverture du 5 oct. 2026'), findsOneWidget);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      final movedRect = tester.getRect(plot);
      await mouse.moveTo(movedRect.centerRight - const Offset(1, 0));
      await tester.pumpAndSettle();
      expect(find.text('9 oct. 2026'), findsOneWidget);
      await mouse.removePointer();
      await tester.dragFrom(
          rect.centerLeft + const Offset(3, 0), Offset(rect.width * .8, 0));
      await tester.pumpAndSettle();
      expect(find.text('À l’ouverture du 5 oct. 2026'), findsNothing);
      await capture(tester, 'performance-${width.toInt()}');
      await tester.ensureVisible(find.text('Rendement').first);
      await tester.tap(find.text('Rendement').first);
      await tester.pumpAndSettle();
      expect(tester.widget<PortfolioCurve>(find.byType(PortfolioCurve)).rate,
          isTrue);
      await capture(tester, 'rendement-${width.toInt()}');
      await tester.tap(find.byIcon(Icons.visibility_outlined));
      await tester.pumpAndSettle();
      expect(find.byType(PortfolioCurve), findsNothing);
      expect(find.byType(Switch), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
