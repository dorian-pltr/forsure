import '../support/mobile_preview.dart';
import 'package:sure_mobile/services/log_service.dart';
import 'package:sure_mobile/widgets/sure_ios_tab_bar.dart';
import 'package:flutter/material.dart';
import 'package:sure_mobile/models/account.dart';
import 'package:sure_mobile/screens/calendar_screen.dart';
import 'package:sure_mobile/screens/cash_flow_screen.dart';
import 'package:sure_mobile/screens/finance_activity_screen.dart';
import 'package:sure_mobile/screens/log_viewer_screen.dart';
import 'package:sure_mobile/providers/categories_provider.dart';
import 'package:sure_mobile/screens/transactions_list_screen.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sure_mobile/l10n/app_localizations.dart';
import 'package:sure_mobile/providers/accounts_provider.dart';
import 'package:sure_mobile/providers/auth_provider.dart';
import 'package:sure_mobile/providers/privacy_provider.dart';
import 'package:sure_mobile/providers/theme_provider.dart';
import 'package:sure_mobile/providers/transactions_provider.dart';
import 'package:sure_mobile/screens/budgets_screen.dart';
import 'package:sure_mobile/screens/main_navigation_screen.dart';
import 'package:sure_mobile/screens/investments_screen.dart';
import 'package:sure_mobile/screens/recent_transactions_screen.dart';
import 'package:sure_mobile/screens/settings_screen.dart';
import 'package:sure_mobile/services/connectivity_service.dart';
import 'package:sure_mobile/services/preferences_service.dart';
import 'package:sure_mobile/theme/sure_theme.dart';

class _Auth extends AuthProvider {
  @override
  bool aiEnabled = false;

  void setAssistant(bool enabled) {
    aiEnabled = enabled;
    notifyListeners();
  }

  @override
  Future<String?> getValidAccessToken() async => token;

  String? token;

  @override
  Future<void> logout() async {}
}

class _DemoAccounts extends AccountsProvider {
  int fetches = 0;

  @override
  Future<bool> fetchAccounts({String? accessToken, bool forceSync = false}) async {
    fetches++;
    return true;
  }

  @override
  List<Account> get accounts => [
        Account(
            id: 'bank',
            name: 'Compte démo',
            balance: 'EUR 640.50',
            currency: 'EUR',
            accountType: 'depository',
            classification: 'asset'),
        Account(
            id: 'fund',
            name: 'Portefeuille démo',
            balance: 'EUR 1520.00',
            balanceCents: 152000,
            currency: 'EUR',
            accountType: 'investment',
            classification: 'asset')
      ];
  @override
  String get familyCurrency => 'EUR';
  @override
  double get netWorthAmount => 2160.50;
  @override
  Map<String, double> get assetTotalsByCurrency => {'EUR': 2160.50};
  @override
  bool get isInitializing => false;
}

class _OnlineConnectivity extends ChangeNotifier
    implements ConnectivityService {
  bool _online = true;
  @override
  bool get isOnline => _online;

  @override
  bool get isOffline => !_online;

  void setOnline(bool online) {
    _online = online;
    notifyListeners();
  }

  @override
  Future<bool> checkConnectivity() async => _online;
}

void main() {
  for (final french in [false, true]) {
    testWidgets(
        'dashboard shortcuts stay usable when Assistant is disabled (French: $french)',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      PreferencesService.resetForTest();
      PackageInfo.setMockInitialValues(
        appName: 'Sure',
        packageName: 'am.sure.mobile',
        version: '2026.11.30',
        buildNumber: '5',
        buildSignature: '',
      );
      tester.view.physicalSize = Size(french ? 320 : 360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await loadPreviewFonts(tester);
      final auth = _Auth();
      addTearDown(auth.dispose);
      final accounts = _DemoAccounts();
      final connectivity = _OnlineConnectivity();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<LogService>.value(
                value: LogService.instance),
            ChangeNotifierProvider<CategoriesProvider>(
                create: (_) => CategoriesProvider()),
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<AccountsProvider>(
                create: (_) => accounts),
            ChangeNotifierProvider<TransactionsProvider>(
                create: (_) => TransactionsProvider()),
            ChangeNotifierProvider<ConnectivityService>(
                create: (_) => connectivity),
            ChangeNotifierProvider<ThemeProvider>(
                create: (_) => ThemeProvider()),
            ChangeNotifierProvider<PrivacyProvider>(
                create: (_) => PrivacyProvider(initialHidden: false)),
          ],
          child: MaterialApp(
            locale: Locale(french ? 'fr' : 'en'),
            theme: SureTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (_, child) =>
                RepaintBoundary(key: const Key("frame"), child: child!),
            home: const MainNavigationScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final initialLoads = accounts.fetches;
      auth.token = 'read-test-only';
      connectivity.setOnline(false);
      connectivity.setOnline(true);
      await tester.pumpAndSettle();
      expect(accounts.fetches, initialLoads + 1);
      auth.token = null;


      final tabs = tester.widget<SureIosTabBar>(find.byType(SureIosTabBar));
      final feed = find.byType(CustomScrollView).first;
      final dockedBottom = tester.getBottomLeft(feed).dy;
      tabs.onFloatingChanged(true);
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(feed).dy, tester.view.physicalSize.height);
      expect(dockedBottom, lessThan(tester.getBottomLeft(feed).dy));
      tabs.onFloatingChanged(false);
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(feed).dy, dockedBottom);

      NavigationBar bar() => tester.widget(find.byType(NavigationBar));
      expect(
        bar()
            .destinations
            .cast<NavigationDestination>()
            .map((tab) => tab.label),
        french
            ? ['Accueil', 'Activité', 'Investir', 'Budget', 'Plus']
            : ['Home', 'Activity', 'Invest', 'Budgets', 'More'],
      );
      expect(find.byType(RecentTransactionsScreen), findsNothing);
      expect(find.byType(BudgetsScreen), findsNothing);

      Future<void> openTab(String label) async {
        await tester.tap(find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        ));
        await tester.pumpAndSettle();
      }

      Future<void> goBack() async {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }

      if (french) {
        expect(find.text('Liquidités'), findsOneWidget);
        expect(find.text('Compte bancaire'), findsWidgets);
        await capture(tester, 'accueil-320');
        await tester.tap(find.text('Investissements'));
        await tester.pumpAndSettle();
        expect(bar().selectedIndex, 2);
        await openTab('Accueil');
        await tester.tap(find.text('Compte démo'));
        await tester.pumpAndSettle();
        expect(find.byType(TransactionsListScreen), findsOneWidget);
        if (french) await capture(tester, 'nav-0');
        await goBack();
      }
      await openTab(french ? 'Activité' : 'Activity');
      expect(find.byType(RecentTransactionsScreen), findsOneWidget);
      if (french) await capture(tester, 'nav-1');
      expect(bar().selectedIndex, 1);
      if (french) {
        await tester.tap(find.byTooltip('Nombre de lignes'));
        await tester.pumpAndSettle();
        expect(find.byType(CheckedPopupMenuItem<int>), findsWidgets);
        await tester.tap(find.byType(CheckedPopupMenuItem<int>).last);
        await tester.pumpAndSettle();
      }

      await openTab(french ? 'Budget' : 'Budgets');
      expect(find.byType(BudgetsScreen), findsOneWidget);
      if (french) await capture(tester, 'nav-2');
      expect(bar().selectedIndex, 3);

      if (french) {
        await tester.tap(find.byTooltip('Échéances récurrentes'));
        await tester.pumpAndSettle();
        expect(find.byType(FinanceActivityScreen), findsOneWidget);
        if (french) await capture(tester, 'nav-3');
        await goBack();
      }
      await tester.tap(find.byTooltip(french ? 'Réglages' : 'Settings'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
      if (french) await capture(tester, 'nav-4');
      if (french) {
        await tester.ensureVisible(find.text('Journal de diagnostic'));
        await tester.tap(find.text('Journal de diagnostic'));
        await tester.pumpAndSettle();
        expect(find.byType(LogViewerScreen), findsOneWidget);
        if (french) await capture(tester, 'nav-5');
        await goBack();
        await tester.scrollUntilVisible(
            find.text('En-têtes de proxy personnalisés'), 160,
            scrollable: find
                .descendant(
                    of: find.byType(SettingsScreen),
                    matching: find.byType(Scrollable))
                .first);
        await tester.tap(find.text('En-têtes de proxy personnalisés'));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        await goBack();
        final l =
            AppLocalizations.of(tester.element(find.byType(SettingsScreen)));
        for (final action in [
          l.settingsClearDataTitle,
          l.settingsResetAccount,
          l.settingsDeleteAccount,
          l.settingsSignOut
        ]) {
          final finder = find.text(action);
          await tester.scrollUntilVisible(finder, 150,
              scrollable: find
                  .descendant(
                      of: find.byType(SettingsScreen),
                      matching: find.byType(Scrollable))
                  .first);
          await tester.tap(finder);
          await tester.pumpAndSettle();
          expect(find.byType(AlertDialog), findsOneWidget);
          await tester.tap(find.text(l.commonCancel).last);
          await tester.pumpAndSettle();
        }
      }
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsNothing);
      expect(bar().selectedIndex, 3);

      await openTab(french ? 'Investir' : 'Invest');
      await tester.pumpAndSettle();
      expect(find.byType(InvestmentsScreen), findsOneWidget);
      await openTab(french ? 'Plus' : 'More');
      expect(find.text(french ? 'Flux de trésorerie' : 'Cash Flow'),
          findsOneWidget);
      expect(find.text('Assistant'), findsNothing);
      if (french) await capture(tester, 'nav-6');
      if (french) {
        for (final e in [
          ('Synchronisations', FinanceActivityScreen),
          ('Calendrier des comptes', CalendarScreen),
          ('Flux de trésorerie', CashFlowScreen)
        ]) {
          await tester.tap(find.text(e.$1));
          await tester.pumpAndSettle();
          expect(find.byType(e.$2), findsOneWidget);
          if (e.$2 == CalendarScreen) expect(find.text('—'), findsOneWidget);
          await capture(tester, 'nav-${e.$2}');
          await goBack();
        }
      }
      auth.setAssistant(true);
      await tester.pumpAndSettle();
      expect(find.text('Assistant'), findsOneWidget);
      expect(bar().destinations, hasLength(5));
      auth.setAssistant(false);
      await tester.pumpAndSettle();
      expect(find.text('Assistant'), findsNothing);
      expect(bar().selectedIndex, 4);
    });
  }
}
