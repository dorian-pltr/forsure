import 'package:flutter/material.dart';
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
  Future<String?> getValidAccessToken() async => null;

  @override
  Future<void> logout() async {}
}

class _EmptyAccounts extends AccountsProvider {
  @override
  bool get isInitializing => false;
}

class _OnlineConnectivity extends ChangeNotifier
    implements ConnectivityService {
  @override
  bool get isOnline => true;

  @override
  bool get isOffline => false;

  @override
  Future<bool> checkConnectivity() async => true;
}

void main() {
  testWidgets('dashboard shortcuts stay usable when Assistant is disabled',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    PreferencesService.resetForTest();
    PackageInfo.setMockInitialValues(
      appName: 'Sure',
      packageName: 'am.sure.mobile',
      version: '2026.11.30',
      buildNumber: '2',
      buildSignature: '',
    );
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = _Auth();
    addTearDown(auth.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<AccountsProvider>(
              create: (_) => _EmptyAccounts()),
          ChangeNotifierProvider<TransactionsProvider>(
              create: (_) => TransactionsProvider()),
          ChangeNotifierProvider<ConnectivityService>(
              create: (_) => _OnlineConnectivity()),
          ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
          ChangeNotifierProvider<PrivacyProvider>(
              create: (_) => PrivacyProvider(initialHidden: false)),
        ],
        child: MaterialApp(
          theme: SureTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const MainNavigationScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    NavigationBar bar() => tester.widget(find.byType(NavigationBar));
    expect(
      bar().destinations.cast<NavigationDestination>().map((tab) => tab.label),
      ['Home', 'Transactions', 'Budgets', 'More'],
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

    await openTab('Transactions');
    expect(find.byType(RecentTransactionsScreen), findsOneWidget);
    expect(bar().selectedIndex, 1);

    await openTab('Budgets');
    expect(find.byType(BudgetsScreen), findsOneWidget);
    expect(bar().selectedIndex, 2);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsNothing);
    expect(bar().selectedIndex, 2);

    await openTab('More');
    expect(find.text('Investments'), findsOneWidget);
    await tester.tap(find.text('Investments'));
    await tester.pumpAndSettle();
    expect(find.byType(InvestmentsScreen), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Cash Flow'), findsOneWidget);
    expect(find.text('Assistant'), findsNothing);
    auth.setAssistant(true);
    await tester.pumpAndSettle();
    expect(find.text('Assistant'), findsOneWidget);
    expect(bar().destinations, hasLength(4));
    auth.setAssistant(false);
    await tester.pumpAndSettle();
    expect(find.text('Assistant'), findsNothing);
    expect(bar().selectedIndex, 3);
  });
}
