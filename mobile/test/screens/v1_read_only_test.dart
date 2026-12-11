import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sure_mobile/l10n/app_localizations.dart';
import 'package:sure_mobile/models/account.dart';
import 'package:sure_mobile/models/account_balance.dart';
import 'package:sure_mobile/models/auth_tokens.dart';
import 'package:sure_mobile/models/portfolio_history.dart';
import 'package:sure_mobile/models/user.dart';
import 'package:sure_mobile/providers/auth_provider.dart';
import 'package:sure_mobile/providers/privacy_provider.dart';
import 'package:sure_mobile/screens/investments_screen.dart';
import 'package:sure_mobile/services/cache_repository.dart';
import 'package:sure_mobile/services/auth_service.dart';
import 'package:sure_mobile/services/device_service.dart';
import 'package:sure_mobile/services/investments_service.dart';
import 'package:sure_mobile/services/portfolio_report.dart';
import 'package:sure_mobile/theme/sure_theme.dart';
import 'package:sure_mobile/widgets/account_detail_header.dart';
import 'package:sure_mobile/widgets/portfolio_curve.dart';
import 'package:sure_mobile/widgets/sure_status.dart';

class _DelayedAuth extends AuthProvider {
  final access = Completer<String?>();
  int requests = 0;

  @override
  Future<String?> getValidAccessToken() {
    requests++;
    return access.future;
  }
}

class _EmptyInvestments extends InvestmentsService {
  @override
  Future<List<InvestmentAccount>> positions(String token) async => [];
}

class _StoredSession extends AuthService {
  int refreshes = 0;
  bool rejected = false;
  bool loggedOut = false;
  Completer<Map<String, dynamic>> refresh = Completer();

  @override
  Future<String?> getStoredAuthMode() async => 'oauth';

  @override
  Future<AuthTokens?> getStoredTokens() async => AuthTokens(
      accessToken: 'expired',
      refreshToken: 'refresh',
      tokenType: 'Bearer',
      expiresIn: 60,
      createdAt: 0);

  @override
  Future<User?> getStoredUser() async => User(
      id: 'test-user',
      email: 'user@example.invalid',
      uiLayout: 'dashboard',
      aiEnabled: false);

  @override
  Future<Map<String, dynamic>> refreshToken({
    required String refreshToken,
    required Map<String, String> deviceInfo,
  }) async {
    refreshes++;
    if (rejected) return {'sessionRejected': true};
    return refresh.future;
  }

  @override
  Future<void> logout() async {
    loggedOut = true;
  }
}

class _Device extends DeviceService {
  @override
  Future<Map<String, String>> getDeviceInfo() async => {'device_id': 'fixture'};
}

class _DelayedReturns extends InvestmentsService {
  final requests = <Completer<PortfolioReport>>[];

  @override
  Future<List<InvestmentAccount>> positions(String token) async => [
        InvestmentAccount(
            Account(
                id: 'fund',
                name: 'Fonds démo',
                balance: '10',
                currency: 'USD',
                accountType: 'investment'),
            []),
        InvestmentAccount(
            Account(
                id: 'alternative',
                name: 'Portefeuille démo',
                balance: '2000',
                currency: 'JPY',
                accountType: 'crypto'),
            []),
      ];

  @override
  Future<PortfolioReport> report(List<InvestmentAccount> wallets, String token,
      DateTime? start, DateTime end,
      {bool Function()? cancelled}) {
    final request = Completer<PortfolioReport>();
    requests.add(request);
    return request.future;
  }

  PortfolioReport fixture(int close) {
    final report = PortfolioReport();
    report.wallets[(account: 'fund', currency: 'USD')] = [
      ReturnDay(DateTime.utc(2026, 9, 15), 1000, close),
    ];
    report.wallets[(account: 'alternative', currency: 'JPY')] = [
      ReturnDay(DateTime.utc(2026, 9, 20), 2000, 2100),
    ];
    return report;
  }
}

Widget _app(AuthProvider auth, Widget child) => MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider(
            create: (_) => PrivacyProvider(initialHidden: false)),
      ],
      child: MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: SureTheme.light.copyWith(platform: TargetPlatform.iOS),
        darkTheme: SureTheme.dark.copyWith(platform: TargetPlatform.iOS),
        home: child,
      ),
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  testWidgets(
      'a stored session survives a transient refresh failure and exits on rejection',
      (tester) async {
    final service = _StoredSession();
    final auth = AuthProvider(authService: service, deviceService: _Device());
    addTearDown(auth.dispose);
    await tester.pump();
    expect(auth.isInitializing, isFalse);
    expect(auth.isAuthenticated, isTrue);
    expect(service.refreshes, 0);

    final first = auth.getValidAccessToken();
    final second = auth.getValidAccessToken();
    await tester.pump();
    expect(service.refreshes, 1);
    service.refresh
        .complete({'success': false, 'error': 'Network unavailable'});
    expect(await first, isNull);
    expect(await second, isNull);
    expect(auth.isAuthenticated, isTrue);
    expect(service.loggedOut, isFalse);

    service.rejected = true;
    expect(await auth.getValidAccessToken(), isNull);
    expect(service.loggedOut, isTrue);
    expect(auth.isAuthenticated, isFalse);
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets(
      'a cold account shows its cached chart before authentication responds',
      (tester) async {
    final end = DateTime.utc(2026, 3, 5);
    final account = Account(
        id: 'foreign-account',
        name: 'Épargne démo',
        balance: '¥12,000',
        balanceCents: 12000,
        currency: 'JPY',
        accountType: 'depository');
    final persistence = MemoryCachePersistence();
    final cache = CacheRepository(persistence: persistence);
    await cache.write(
      'accounts:detail:foreign-account',
      {
        'account': account.toJson(),
        'balances': [
          for (final (offset, units) in [(1, 11500), (0, 12000)])
            AccountBalance(
                    id: '$offset',
                    date: end.subtract(Duration(days: offset)),
                    currency: 'JPY',
                    balance: '$units',
                    balanceCents: units)
                .toJson()
        ],
        'holdings': [],
        'end': end.toIso8601String()
      },
      ttl: CacheTtls.accountDetail,
    );
    final auth = _DelayedAuth();
    addTearDown(auth.dispose);
    await tester.pumpWidget(_app(
        auth,
        Scaffold(
          body: AccountDetailHeader(
              account: account,
              cache: CacheRepository(persistence: persistence)),
        )));
    await tester.pump();
    await tester.pump();
    expect(find.text('Solde sur 7 jours'), findsOneWidget);
    expect(find.byKey(const ValueKey('account-balance-plot')), findsOneWidget);
    expect(auth.access.isCompleted, isFalse);
    auth.access.complete(null);
    await tester.pumpAndSettle();
    expect(find.text('Solde sur 7 jours'), findsOneWidget);
  });

  testWidgets('a fresh account detail is reused until a manual refresh',
      (tester) async {
    final now = DateTime.now();
    final end = DateTime.utc(now.year, now.month, now.day);
    final account = Account(
      id: 'demo-account',
      name: 'Épargne démo',
      balance: '¥12,000',
      balanceCents: 12000,
      currency: 'JPY',
      accountType: 'depository',
    );
    final cache = CacheRepository(
      persistence: MemoryCachePersistence(),
      clock: () => now.subtract(const Duration(minutes: 4)),
    );
    await cache.write(
      'accounts:detail:demo-account',
      {
        'account': account.toJson(),
        'balances': [],
        'holdings': [],
        'end': end.toIso8601String(),
        'complete': true,
      },
      ttl: const Duration(minutes: 2),
    );
    final auth = _DelayedAuth();
    addTearDown(auth.dispose);
    await tester.pumpWidget(_app(auth,
        Scaffold(body: AccountDetailHeader(account: account, cache: cache))));
    await tester.pumpAndSettle();
    expect(auth.requests, 0);

    await tester.tap(find.byTooltip('Actualiser les détails du compte'));
    await tester.pump();
    expect(auth.requests, 1);
    auth.access.complete(null);
    await tester.pumpAndSettle();
  });

  testWidgets('an empty instance shows a localized investment empty state',
      (tester) async {
    final auth = _DelayedAuth();
    addTearDown(auth.dispose);
    final service = _EmptyInvestments();
    addTearDown(service.close);
    await tester.pumpWidget(_app(auth, InvestmentsScreen(service: service)));
    expect(find.byType(SureLoading), findsOneWidget);
    auth.access.complete('fixture');
    await tester.pumpAndSettle();
    expect(find.text('Aucun compte de placement ou de crypto'), findsOneWidget);
    expect(find.byType(SureLoading), findsNothing);
  });

  testWidgets('a slow previous range cannot replace the selected chart',
      (tester) async {
    tester.view.physicalSize = const Size(390, 1050);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = _DelayedAuth()..access.complete('fixture');
    final service = _DelayedReturns();
    addTearDown(auth.dispose);
    addTearDown(service.close);
    await tester.pumpWidget(_app(auth, InvestmentsScreen(service: service)));
    await tester.pump();
    await tester.pump();
    expect(service.requests, hasLength(1));
    final fullPerformanceTab = find.text('Performance');
    await tester.tap(fullPerformanceTab.evaluate().isNotEmpty
        ? fullPerformanceTab
        : find.byTooltip('Performance'));
    await tester.pump();
    await tester.ensureVisible(find.text('3M'));
    await tester.tap(find.text('3M'));
    await tester.pump();
    await tester.pump();
    expect(service.requests, hasLength(2));
    expect(find.byType(PortfolioCurve), findsNothing);

    service.requests.last.complete(service.fixture(2400));
    await tester.pumpAndSettle();
    Map<String, int> displayedCloses() => {
      for (final chart in tester.widgetList<PortfolioCurve>(
          find.byType(PortfolioCurve)))
        chart.currency: chart.points.last.day.close,
    };
    expect(displayedCloses(), {'USD': 2400, 'JPY': 2100});
    service.requests.first.complete(service.fixture(1200));
    await tester.pumpAndSettle();
    expect(displayedCloses(), {'USD': 2400, 'JPY': 2100});
  });
}
