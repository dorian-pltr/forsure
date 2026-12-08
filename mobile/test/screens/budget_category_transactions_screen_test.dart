import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sure_mobile/l10n/app_localizations.dart';
import 'package:sure_mobile/providers/auth_provider.dart';
import 'package:sure_mobile/providers/categories_provider.dart';
import 'package:sure_mobile/providers/merchants_provider.dart';
import 'package:sure_mobile/providers/privacy_provider.dart';
import 'package:sure_mobile/providers/tags_provider.dart';
import 'package:sure_mobile/providers/transaction_splits_provider.dart';
import 'package:sure_mobile/screens/budget_category_transactions_screen.dart';
import 'package:sure_mobile/screens/transaction_edit_screen.dart';
import 'package:sure_mobile/services/transactions_service.dart';
import 'package:sure_mobile/theme/sure_theme.dart';
import 'package:sure_mobile/widgets/sure_list_group.dart';
import 'package:sure_mobile/widgets/transaction_list_rows.dart';

String _page(String name, {required int page, required int pages}) =>
    '{"transactions":[{"id":"$name","account":{"id":"a1"},"name":"$name",'
    '"date":"2026-10-03","amount":"\$1.00","currency":"USD",'
    '"classification":"expense",'
    '"category":{"id":"cat_food","name":"Food"}}],'
    '"pagination":{"page":$page,"per_page":50,"total_count":2,'
    '"total_pages":$pages}}';

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });

  Widget harness(
    TransactionsService service, {
    Future<String?> Function()? loader,
  }) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
            create: (_) => PrivacyProvider(initialHidden: false)),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => CategoriesProvider()),
        ChangeNotifierProvider(create: (_) => MerchantsProvider()),
        ChangeNotifierProvider(create: (_) => TagsProvider()),
        ChangeNotifierProvider(create: (_) => TransactionSplitsProvider()),
      ],
      child: MaterialApp(
        theme: SureTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BudgetCategoryTransactionsScreen(
          title: 'Food',
          periodLabel: 'October 2026',
          categoryIds: const ['cat_food'],
          startDate: DateTime(2026, 10, 1),
          endDate: DateTime(2026, 10, 31),
          service: service,
          accessTokenLoader: loader ?? () async => 'token',
        ),
      ),
    );
  }

  testWidgets('without an access token shows the error state, not empty',
      (tester) async {
    final service = TransactionsService(
      client: MockClient((_) async => http.Response('{}', 500)),
    );
    await tester.pumpWidget(harness(service, loader: () async => null));
    await tester.pumpAndSettle();

    expect(find.text('Unable to load data'), findsOneWidget);
    expect(find.text('Try Again'), findsOneWidget);
    expect(find.textContaining('No transactions'), findsNothing);
  });

  testWidgets('retrying a failed refresh reloads page one', (tester) async {
    final pages = <String>[];
    var failNext = false;
    final service = TransactionsService(
      client: MockClient((request) async {
        final page = request.url.queryParameters['page']!;
        pages.add(page);
        if (failNext) {
          failNext = false;
          return http.Response('{}', 500);
        }
        return http.Response(_page('Row $page', page: 1, pages: 2), 200);
      }),
    );
    await tester.pumpWidget(harness(service));
    await tester.pumpAndSettle();
    expect(pages, ['1']);

    failNext = true;
    await tester.fling(find.text('Row 1'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(pages, ['1', '1']);
    expect(find.textContaining('Refresh failed'), findsOneWidget);
    expect(find.byTooltip('Try Again'), findsOneWidget);

    await tester.tap(find.byTooltip('Try Again'));
    await tester.pumpAndSettle();
    expect(pages, ['1', '1', '1']);
    expect(find.text('Row 1'), findsOneWidget);
  });

  testWidgets('groups budget rows by day and opens the selected transaction',
      (tester) async {
    final requests = <Uri>[];
    final service = TransactionsService(
      client: MockClient((request) async {
        requests.add(request.url);
        final page = int.parse(request.url.queryParameters['page']!);
        final name = requests.length == 3 ? 'Updated transaction' : 'Row $page';
        return http.Response(_page(name, page: page, pages: 2), 200);
      }),
    );
    await tester.pumpWidget(harness(service));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Load more'));
    await tester.pumpAndSettle();
    expect(find.byType(SureListGroup), findsOneWidget);
    expect(find.byType(TransactionListRow), findsNWidgets(2));

    await tester.tap(find.text('Row 2'));
    await tester.pumpAndSettle();
    final editor = find.byType(TransactionEditScreen);
    expect(editor, findsOneWidget);
    expect(
        tester.widget<TransactionEditScreen>(editor).transaction.id, 'Row 2');

    Navigator.of(tester.element(editor)).pop(true);
    await tester.pumpAndSettle();
    expect(requests.map((url) => url.queryParameters['page']), ['1', '2', '1']);
    expect(requests.last.queryParametersAll['category_ids[]'], ['cat_food']);
    expect(find.text('Updated transaction'), findsOneWidget);
    expect(find.text('Row 2'), findsNothing);
  });
}
