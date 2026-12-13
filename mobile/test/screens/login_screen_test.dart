import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sure_mobile/l10n/app_localizations.dart';
import 'package:sure_mobile/models/sso_provider.dart';
import 'package:sure_mobile/providers/auth_provider.dart';
import 'package:sure_mobile/screens/login_screen.dart';
import 'package:sure_mobile/theme/sure_theme.dart';

class _FakeAuthProvider extends AuthProvider {
  final List<SsoProvider>? providers;
  @override
  final String? errorMessage;

  _FakeAuthProvider(this.providers, {this.errorMessage});

  @override
  Future<List<SsoProvider>?> fetchSsoProviders() async => providers;
}

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<void> pumpLogin(WidgetTester tester, List<SsoProvider>? providers,
      {String? error, Locale locale = const Locale('en')}) {
    return tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => _FakeAuthProvider(providers, errorMessage: error),
        child: MaterialApp(
          theme: SureTheme.light,
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const LoginScreen(),
        ),
      ),
    );
  }

  testWidgets('keeps the login form in French when the server sends prose',
      (tester) async {
    const raw = 'Upstream proxy returned a diagnostic in English';
    await pumpLogin(tester, const [], error: raw, locale: const Locale('fr'));
    await tester.pumpAndSettle();
    expect(find.text(raw), findsNothing);
    expect(find.text('Impossible de se connecter. Vérifie tes identifiants et réessaie.'),
        findsOneWidget);
  });

  testWidgets('renders one button per configured SSO provider', (tester) async {
    await pumpLogin(tester, const [
      SsoProvider(
          name: 'openid_connect',
          strategy: 'openid_connect',
          label: 'Authentik'),
      SsoProvider(
          name: 'google_oauth2',
          strategy: 'google_oauth2',
          label: 'Sign in with Google'),
    ]);
    await tester.pumpAndSettle();

    expect(find.text('Authentik'), findsOneWidget);
    expect(find.text('Sign in with Google'), findsOneWidget);
  });

  testWidgets('hides SSO when no providers are configured', (tester) async {
    await pumpLogin(tester, const []);
    await tester.pumpAndSettle();

    expect(find.text('Sign in with Google'), findsNothing);
    expect(find.text('or'), findsNothing);
  });

  testWidgets('keeps backend configuration in the settings icon only',
      (tester) async {
    await pumpLogin(tester, const []);
    await tester.pumpAndSettle();

    expect(find.byTooltip('Backend Settings'), findsOneWidget);
    expect(find.text('Sure server URL:'), findsNothing);
  });

  testWidgets('falls back to Google when the provider list is unavailable',
      (tester) async {
    await pumpLogin(tester, null);
    await tester.pumpAndSettle();

    expect(find.text('Sign in with Google'), findsOneWidget);
  });
}
