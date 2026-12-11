import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sure_mobile/l10n/app_localizations.dart';
import 'package:sure_mobile/models/account.dart';
import 'package:sure_mobile/models/category.dart';
import 'package:sure_mobile/models/offline_transaction.dart';
import 'package:sure_mobile/providers/auth_provider.dart';
import 'package:sure_mobile/providers/categories_provider.dart';
import 'package:sure_mobile/providers/privacy_provider.dart';
import 'package:sure_mobile/providers/transaction_splits_provider.dart';
import 'package:sure_mobile/providers/transactions_provider.dart';
import 'package:sure_mobile/screens/transactions_list_screen.dart';
import 'package:sure_mobile/services/account_detail_service.dart';
import 'package:sure_mobile/theme/sure_theme.dart';
import 'package:sure_mobile/widgets/sure_time_series_chart.dart';

import '../support/mobile_preview.dart';

class _Auth extends AuthProvider {
  @override
  Future<String?> getValidAccessToken() async => 'fixture';
}

class _Categories extends CategoriesProvider {
  @override
  final categories = [
    Category(id: 'market', name: 'Courses'),
    Category(id: 'transport', name: 'Transports'),
  ];

  @override
  Future<void> fetchCategories({required String accessToken}) async {}
}

class _Transactions extends TransactionsProvider {
  _Transactions(this.entries);

  final List<OfflineTransaction> entries;

  @override
  List<OfflineTransaction> get offlineTransactions => entries;

  @override
  Future<void> fetchTransactions({
    required String? accessToken,
    String? accountId,
    bool forceSync = false,
  }) async {}
}

String _iso(DateTime date) => date.toIso8601String().split('T').first;

void main() {
  testWidgets(
      'a compact account uses the localized seven-day interactive chart',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await loadPreviewFonts(tester);
    final privacy = PrivacyProvider(initialHidden: false);
    addTearDown(privacy.dispose);
    final account = Account(
      id: 'savings',
      name: 'Fortuneo · Livret A',
      currency: 'EUR',
      balance: '90.00',
      balanceCents: 9000,
      accountType: 'depository',
      classification: 'asset',
      subtype: 'savings',
      status: 'active',
      institutionName: 'Fortuneo',
      cashBalanceCents: 9000,
    );
    final entry = OfflineTransaction(
      id: 'tx',
      localId: 'tx',
      accountId: account.id,
      date: '2026-12-01',
      currency: 'EUR',
      amount: '10.00',
      nature: 'expense',
      name: 'Virement vers le compte courant',
      syncStatus: SyncStatus.synced,
    );
    final transactions = _Transactions([entry]);
    addTearDown(transactions.dispose);
    final balanceQueries = <Uri>[];
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/balances')) {
        balanceQueries.add(request.url);
        final dates = request.url.queryParameters;
        final start = DateTime.parse(dates['start_date']!);
        final end = DateTime.parse(dates['end_date']!);
        Map<String, Object> balance(DateTime day, int amount) => {
              'id': _iso(day),
              'date': _iso(day),
              'currency': 'EUR',
              'balance': '${amount / 100}',
              'balance_cents': amount,
            };
        return http.Response(
          jsonEncode({
            'balances': [
              balance(end, 9000),
              balance(end.subtract(const Duration(days: 1)), 12000),
              balance(start, 11000),
              balance(start.subtract(const Duration(days: 1)), 50000),
            ]
          }),
          200,
        );
      }
      return http.Response(jsonEncode(account.toJson()), 200);
    });
    addTearDown(client.close);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>(create: (_) => _Auth()),
        ChangeNotifierProvider<CategoriesProvider>(
            create: (_) => _Categories()),
        ChangeNotifierProvider<TransactionSplitsProvider>(
            create: (_) => TransactionSplitsProvider()),
        ChangeNotifierProvider<PrivacyProvider>.value(value: privacy),
        ChangeNotifierProvider<TransactionsProvider>.value(value: transactions),
      ],
      child: MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: SureTheme.light,
        builder: (_, child) =>
            RepaintBoundary(key: const Key('frame'), child: child!),
        home: TransactionsListScreen(
          account: account,
          accountDetailService: AccountDetailService(client: client),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final dates = balanceQueries.single.queryParameters;
    expect(
      DateTime.parse(dates['end_date']!)
          .difference(DateTime.parse(dates['start_date']!))
          .inDays,
      6,
    );
    expect(find.text('Compte d’épargne'), findsOneWidget);
    expect(find.text('active'), findsNothing);
    expect(find.text('savings'), findsNothing);
    expect(find.textContaining('Liquidités'), findsNothing);
    expect(find.text('Solde sur 7 jours'), findsOneWidget);
    final chart =
        tester.widget<SureTimeSeriesChart>(find.byType(SureTimeSeriesChart));
    expect(chart.points.map((p) => p.value), [110, 120, 90]);
    expect(chart.compact, isTrue);
    final plot = find.byKey(const ValueKey('account-balance-plot'));
    await capture(tester, 'account-week-320');
    await tester.tapAt(
        tester.getTopLeft(plot) + Offset(2, tester.getSize(plot).height / 2));
    await tester.pumpAndSettle();
    expect(find.textContaining('110,00'), findsOneWidget);
    final row = find.byKey(const ValueKey('account-row-tx'));
    await tester.ensureVisible(row);
    expect(tester.getSize(row).height, lessThan(90));

    await privacy.setHidden(true);
    await tester.pumpAndSettle();
    expect(plot, findsNothing);
    expect(find.textContaining('110,00'), findsNothing);

    Future<void> openCategoryFilter(String label) async {
      final trigger = find.text(label);
      await tester.ensureVisible(trigger);
      await tester.tap(trigger);
      await tester.pumpAndSettle();
    }

    await openCategoryFilter('Catégorie');
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Courses'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(
      TextButton,
      MaterialLocalizations.of(tester.element(find.byType(BottomSheet))).okButtonLabel,
    ));
    await tester.pumpAndSettle();
    expect(row, findsNothing);
    expect(find.text('Aucune opération dans cette catégorie'), findsOneWidget);
    await openCategoryFilter('Catégorie · 1');
    await tester.tap(find.widgetWithText(ListTile, 'Tout'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(
      TextButton,
      MaterialLocalizations.of(tester.element(find.byType(BottomSheet))).okButtonLabel,
    ));
    await tester.pumpAndSettle();
    expect(row, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
