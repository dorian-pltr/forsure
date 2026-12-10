import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sure_mobile/l10n/app_localizations.dart';
import 'package:sure_mobile/models/account.dart';
import 'package:sure_mobile/models/offline_transaction.dart';
import 'package:sure_mobile/providers/accounts_provider.dart';
import 'package:sure_mobile/providers/auth_provider.dart';
import 'package:sure_mobile/providers/privacy_provider.dart';
import 'package:sure_mobile/providers/transactions_provider.dart';
import 'package:sure_mobile/screens/recent_transactions_screen.dart';
import 'package:sure_mobile/theme/sure_theme.dart';

class _LocalAuth extends AuthProvider {
  @override
  bool get isAuthenticated => true;

  @override
  Future<String?> getValidAccessToken() async => null;
}

class _LocalTransactions extends TransactionsProvider {
  _LocalTransactions(this.entries);

  List<OfflineTransaction> entries;

  @override
  List<OfflineTransaction> get offlineTransactions => entries;

  @override
  Future<void> fetchTransactions({
    required String? accessToken,
    String? accountId,
    bool forceSync = false,
  }) async {}

  void categorize(String id) {
    entries = [
      for (final entry in entries)
        entry.id == id
            ? entry.copyWith(categoryId: 'food', categoryName: 'Courses')
            : entry,
    ];
    notifyListeners();
  }
}

class _Accounts extends AccountsProvider {
  @override
  List<Account> get accounts => [
        Account(
          id: 'closed',
          name: 'Compte archivé',
          balance: '0',
          currency: 'EUR',
          accountType: 'depository',
          status: 'disabled',
        ),
      ];
}

void main() {
  testWidgets(
      'counts eligible operations before the display limit and live edits',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    OfflineTransaction entry(
      String name, {
      String date = '2026-12-10',
      String account = 'checking',
      String? categoryId,
      String kind = 'standard',
      bool excluded = false,
      bool splitParent = false,
      SyncStatus status = SyncStatus.synced,
    }) =>
        OfflineTransaction(
          id: name,
          localId: name,
          accountId: account,
          name: name,
          date: date,
          amount: '10',
          currency: 'EUR',
          nature: 'expense',
          categoryId: categoryId,
          kind: kind,
          excluded: excluded,
          splitParent: splitParent,
          syncStatus: status,
        );

    final transactions = _LocalTransactions([
      for (var i = 0; i < 21; i++) entry('Courses $i', categoryId: 'food'),
      entry('Virement interne', kind: 'funds_movement'),
      entry('Paiement de carte', kind: 'cc_payment'),
      entry('Opération exclue', excluded: true),
      entry('Opération fractionnée', splitParent: true),
      entry('Suppression en cours', status: SyncStatus.pendingDelete),
      entry('Sur un compte archivé', account: 'closed'),
      entry('Apport à catégoriser',
          kind: 'investment_contribution', date: '2026-12-01'),
      entry('Ancienne dépense à catégoriser', date: '2026-11-30'),
    ]);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => _LocalAuth()),
          ChangeNotifierProvider<AccountsProvider>(create: (_) => _Accounts()),
          ChangeNotifierProvider<PrivacyProvider>(
              create: (_) => PrivacyProvider(initialHidden: false)),
          ChangeNotifierProvider<TransactionsProvider>(
              create: (_) => transactions),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: SureTheme.light,
          home: const RecentTransactionsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final filter =
        find.byKey(const ValueKey('uncategorized-transactions-filter'));
    expect(find.text('Non catégorisées (2)'), findsOneWidget);
    expect(find.text('Ancienne dépense à catégoriser'), findsNothing);

    await tester.tap(filter);
    await tester.pumpAndSettle();

    expect(find.text('Apport à catégoriser'), findsOneWidget);
    expect(find.text('Ancienne dépense à catégoriser'), findsOneWidget);
    expect(find.text('Courses 0'), findsNothing);
    expect(find.text('Virement interne'), findsNothing);

    transactions.categorize('Ancienne dépense à catégoriser');
    await tester.pumpAndSettle();
    expect(find.text('Non catégorisées (1)'), findsOneWidget);
    expect(find.text('Ancienne dépense à catégoriser'), findsNothing);

    transactions.categorize('Apport à catégoriser');
    await tester.pumpAndSettle();
    expect(find.text('Non catégorisées (0)'), findsOneWidget);
    expect(find.text('Aucune opération non catégorisée'), findsOneWidget);

    await tester.tap(filter);
    await tester.pumpAndSettle();
    expect(find.text('Courses 0'), findsOneWidget);
  });
}
