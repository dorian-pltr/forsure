import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sure_mobile/l10n/app_localizations.dart';
import 'package:sure_mobile/models/account.dart';
import 'package:sure_mobile/providers/accounts_provider.dart';
import 'package:sure_mobile/providers/auth_provider.dart';
import 'package:sure_mobile/providers/categories_provider.dart';
import 'package:sure_mobile/providers/merchants_provider.dart';
import 'package:sure_mobile/providers/privacy_provider.dart';
import 'package:sure_mobile/providers/tags_provider.dart';
import 'package:sure_mobile/providers/transaction_splits_provider.dart';
import 'package:sure_mobile/screens/calendar_screen.dart';
import 'package:sure_mobile/screens/transaction_edit_screen.dart';
import 'package:sure_mobile/services/transactions_service.dart';
import 'package:sure_mobile/theme/sure_theme.dart';
import 'package:sure_mobile/widgets/sure_filter.dart';
import 'package:sure_mobile/widgets/sure_select_field.dart';
import 'package:sure_mobile/widgets/transaction_list_rows.dart';

class _Accounts extends AccountsProvider {
  static const id = 'calendar-test-account';

  @override
  final accounts = [
    Account(
      id: id,
      name: 'Compte fictif',
      balance: '€100.00',
      currency: 'EUR',
      classification: 'asset',
      accountType: 'depository',
    ),
  ];
}

class _Auth extends AuthProvider {
  String? token = 'fixture';

  @override
  Future<String?> getValidAccessToken() async => token;
}

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
      'a day opens in one tap, uses activity rows and reloads after editing',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 750));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final now = DateTime.now();
    DateTime date(int day) => DateTime(now.year, now.month, day);
    String dateString(int day) =>
        DateFormat('yyyy-MM-dd', 'en').format(date(day));
    final requests = <Uri>[];
    final auth = _Auth();
    addTearDown(auth.dispose);

    Map<String, Object> row(String id, String name, int day, String amount,
            {String currency = 'EUR', bool splitParent = false}) =>
        {
          'id': id,
          'name': name,
          'date': dateString(day),
          'account_id': _Accounts.id,
          'classification': amount.startsWith('-') ? 'income' : 'expense',
          'amount': amount,
          'amount_decimal': amount,
          'currency': currency,
          'split_parent': splitParent,
          'category': {'id': 'demo-category', 'name': 'Courses'},
        };

    final service = TransactionsService(
      client: MockClient((request) async {
        requests.add(request.url);
        return http.Response(
            jsonEncode({
              'transactions': [
                row('old-parent', 'Opération parente', 5, '0.30',
                    splitParent: true),
                row('bread', requests.length == 1 ? 'Pain' : 'Pain complet', 5,
                    '0.10'),
                row('fruit', 'Fruit', 5, '0.20'),
                row('credit', 'Remboursement', 5, '-0.30'),
                row('foreign', 'Dépense en dollars', 6, '0.10',
                    currency: 'USD'),
              ],
              'pagination': {'total_pages': 1},
            }),
            200);
      }),
    );
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<AccountsProvider>(create: (_) => _Accounts()),
        ChangeNotifierProvider(
            create: (_) => PrivacyProvider(initialHidden: false)),
        ChangeNotifierProvider(create: (_) => CategoriesProvider()),
        ChangeNotifierProvider(create: (_) => MerchantsProvider()),
        ChangeNotifierProvider(create: (_) => TagsProvider()),
        ChangeNotifierProvider(create: (_) => TransactionSplitsProvider()),
      ],
      child: MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: SureTheme.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.25)),
          child: child!,
        ),
        home: CalendarScreen(service: service),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byType(SureFilter<void>), findsNWidgets(2));
    expect(find.byType(SureFilter<String>), findsOneWidget);
    expect(find.byType(SureSelectField<String?>), findsOneWidget);
    final empty = find.byKey(ValueKey(date(2)));
    expect(
        find.descendant(of: empty, matching: find.text('0,00')), findsNothing);
    expect(
        find.descendant(
            of: find.byKey(ValueKey(date(5))), matching: find.text('0,00')),
        findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(ValueKey(date(6))), matching: find.text('—')),
        findsOneWidget);

    await tester.tap(empty);
    await tester.pumpAndSettle();
    expect(find.text('Aucune opération ce jour-là'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    final material =
        MaterialLocalizations.of(tester.element(find.byType(AppBar)));
    await tester.tap(find.byTooltip(material.backButtonTooltip));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey(date(5))));
    await tester.pumpAndSettle();
    expect(find.byType(TransactionListRow), findsNWidgets(3));
    expect(find.text('Opération parente'), findsNothing);
    expect(find.textContaining(RegExp(r'0,00\s+€')), findsOneWidget);
    expect(requests, hasLength(1));

    // The transaction's cached fields remain readable without a session token.
    auth.token = null;
    await tester.tap(find.text('Pain'));
    await tester.pumpAndSettle();
    final editor = find.byType(TransactionEditScreen);
    expect(
        tester.widget<TransactionEditScreen>(editor).transaction.id, 'bread');
    auth.token = 'fixture';
    Navigator.of(tester.element(editor)).pop(true);
    await tester.pumpAndSettle();
    expect(find.text('Pain complet'), findsOneWidget);
    expect(requests, hasLength(2));
    expect(requests.last.queryParameters['account_id'], _Accounts.id);
  });
}
