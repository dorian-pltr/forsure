import '../support/mobile_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sure_mobile/l10n/app_localizations.dart';
import 'package:sure_mobile/models/account.dart';
import 'package:sure_mobile/models/offline_transaction.dart';
import 'package:sure_mobile/providers/auth_provider.dart';
import 'package:sure_mobile/providers/categories_provider.dart';
import 'package:sure_mobile/providers/chat_provider.dart';
import 'package:sure_mobile/providers/merchants_provider.dart';
import 'package:sure_mobile/providers/privacy_provider.dart';
import 'package:sure_mobile/providers/tags_provider.dart';
import 'package:sure_mobile/providers/transaction_splits_provider.dart';
import 'package:sure_mobile/providers/transactions_provider.dart';
import 'package:sure_mobile/screens/backend_config_screen.dart';
import 'package:sure_mobile/screens/biometric_lock_screen.dart';
import 'package:sure_mobile/screens/chat_conversation_screen.dart';
import 'package:sure_mobile/screens/chat_list_screen.dart';
import 'package:sure_mobile/screens/intro_screen.dart';
import 'package:sure_mobile/screens/sso_onboarding_screen.dart';
import 'package:sure_mobile/screens/transaction_edit_screen.dart';
import 'package:sure_mobile/screens/transactions_list_screen.dart';
import 'package:sure_mobile/theme/sure_theme.dart';

class _OfflineAuth extends AuthProvider {
  @override
  Future<String?> getValidAccessToken() async => null;
  @override
  Future<void> logout() async {}
}

void main() {
  final demoAccount = Account(
      id: 'demo',
      name: 'Compte de démonstration',
      currency: 'EUR',
      balance: '10.00',
      accountType: 'depository');
  final entry = OfflineTransaction(
      localId: 'demo-1',
      accountId: demoAccount.id,
      name: 'Achat démo',
      currency: 'EUR',
      date: '2026-10-12',
      amount: '8.50',
      nature: 'expense');
  final routes = <String, Widget>{
    'Configuration': const BackendConfigScreen(),
    'Associer ton compte': const SsoOnboardingScreen(),
    'Application verrouillée': BiometricLockScreen(onUnlocked: () {}),
    'Premiers pas': const Scaffold(body: IntroScreen()),
    'Discussions': const ChatListScreen(),
    'Nouvelle conversation': const ChatConversationScreen(chatId: null),
    demoAccount.name: TransactionsListScreen(account: demoAccount),
    'Modifier l’opération': TransactionEditScreen(transaction: entry),
  };
  for (final route in routes.entries) {
    testWidgets('French mobile route – ${route.key}', (tester) async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await loadPreviewFonts(tester);
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => _OfflineAuth()),
          ChangeNotifierProvider(create: (_) => CategoriesProvider()),
          ChangeNotifierProvider(create: (_) => ChatProvider()),
          ChangeNotifierProvider(create: (_) => MerchantsProvider()),
          ChangeNotifierProvider(
              create: (_) => PrivacyProvider(initialHidden: false)),
          ChangeNotifierProvider(create: (_) => TagsProvider()),
          ChangeNotifierProvider(create: (_) => TransactionSplitsProvider()),
          ChangeNotifierProvider(create: (_) => TransactionsProvider()),
        ],
        child: MaterialApp(
            locale: const Locale('fr'),
            theme: SureTheme.light.copyWith(platform: TargetPlatform.iOS),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (_, child) =>
                RepaintBoundary(key: const Key('frame'), child: child!),
            home: route.value),
      ));
      await tester.pumpAndSettle();
      expect(find.text(route.key), findsWidgets);
      await capture(tester, 'aux-${route.value.runtimeType}');
      expect(tester.takeException(), isNull);
    });
  }
}
