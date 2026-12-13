import 'dart:async';
import 'package:flutter/cupertino.dart'
    show CupertinoActivityIndicator, CupertinoSliverRefreshControl;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sure_mobile/l10n/app_localizations.dart';
import 'package:sure_mobile/providers/budgets_provider.dart';
import 'package:sure_mobile/providers/privacy_provider.dart';
import 'package:sure_mobile/screens/budget_category_transactions_screen.dart';
import 'package:sure_mobile/screens/budgets_screen.dart';
import 'package:sure_mobile/services/budgets_service.dart';
import 'package:sure_mobile/services/preferences_service.dart';
import 'package:sure_mobile/theme/sure_theme.dart';
import 'package:sure_mobile/widgets/budget_category_row.dart';
import 'package:sure_mobile/widgets/budget_progress_bar.dart';
import 'package:sure_mobile/widgets/sure_app_bar_title.dart';

import '../support/budget_fixtures.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PreferencesService.resetForTest();
  });

  BudgetsProvider buildProvider({List<Map<String, dynamic>>? budgets}) {
    return BudgetsProvider(
      service: BudgetsService(client: budgetsMockClient(budgets: budgets)),
      clock: () => DateTime(2026, 10, 19),
    );
  }

  Widget harness(
    BudgetsProvider provider, {
    required bool hidden,
    Future<String?> Function()? loader,
    Locale locale = const Locale('en'),
    TargetPlatform platform = TargetPlatform.android,
  }) {
    return ChangeNotifierProvider<PrivacyProvider>(
      create: (_) => PrivacyProvider(initialHidden: hidden),
      child: MaterialApp(
        theme: SureTheme.light.copyWith(platform: platform),
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: BudgetsScreen(
          provider: provider,
          accessTokenLoader: loader ?? () async => 'token',
        ),
      ),
    );
  }

  Future<void> pumpScreen(
    WidgetTester tester,
    BudgetsProvider provider, {
    bool hidden = false,
    Future<String?> Function()? loader,
    Locale locale = const Locale('en'),
    TargetPlatform platform = TargetPlatform.android,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      harness(provider,
          hidden: hidden, loader: loader, locale: locale, platform: platform),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows totals, nested categories and over-budget state',
      (tester) async {
    final semantics = tester.ensureSemantics();
    addTearDown(semantics.dispose);
    await pumpScreen(tester, buildProvider());

    expect(find.text('October 2026'), findsOneWidget);
    expect(find.text('Budgeted'), findsOneWidget);
    expect(find.text(r'$2,000.00'), findsOneWidget);
    expect(find.text(r'$1,500.00'), findsOneWidget);
    expect(find.text(r'$500.00'), findsOneWidget);

    expect(find.byType(BudgetCategoryRow), findsNWidgets(4));
    expect(find.text('Gifts'), findsNothing);
    expect(find.text('Groceries'), findsOneWidget);
    expect(find.text(r'$120.00 over'), findsOneWidget);
    expect(tester.getSemantics(find.text(r'$120.00 over')).label,
        r'$120.00 over');
    expect(find.text('Over budget'), findsNothing);
    expect(find.text('Near limit'), findsOneWidget);
    expect(find.text('Shared budget'), findsNothing);
    expect(find.text(r'+$50.00 rolled over'), findsOneWidget);

    final groceries = find.byKey(const ValueKey('budget-category-bc_groceries'));
    final restaurants =
        find.byKey(const ValueKey('budget-category-bc_restaurants'));
    final progressBar = find.byType(BudgetProgressBar);
    expect(
        find.descendant(of: groceries, matching: progressBar), findsOneWidget);
    expect(
      tester
          .widget<BudgetProgressBar>(
            find.descendant(of: groceries, matching: progressBar),
          )
          .overBudget,
      isTrue,
    );
    expect(
        find.descendant(of: restaurants, matching: progressBar), findsNothing);
    expect(tester.getSize(restaurants).height, greaterThanOrEqualTo(44));
    expect(tester.getSize(restaurants).height,
        lessThan(tester.getSize(groceries).height));

    // Planned future months stay reachable from the current month.
    final next = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.chevron_right),
    );
    expect(next.onPressed, isNotNull);
  });

  testWidgets('over-budget filter shows only over-budget lines',
      (tester) async {
    await pumpScreen(tester, buildProvider());

    await tester.tap(find.text('Over budget (1)'));
    await tester.pumpAndSettle();

    expect(find.byType(BudgetCategoryRow), findsOneWidget);
    expect(find.text('Groceries'), findsOneWidget);
    expect(find.text('Transport'), findsNothing);
  });

  testWidgets('privacy mode masks every amount', (tester) async {
    await pumpScreen(tester, buildProvider(), hidden: true);

    expect(find.text(r'$2,000.00'), findsNothing);
    expect(find.textContaining(r'$1,500.00'), findsNothing);
    expect(find.text(r'$••••'), findsWidgets);
    expect(find.text(r'$•••• over'), findsOneWidget);
    // The bars would give the share spent away.
    final bars =
        tester.widgetList<BudgetProgressBar>(find.byType(BudgetProgressBar));
    expect(bars, isNotEmpty);
    expect(bars.every((bar) => bar.hidden), isTrue);
  });

  testWidgets(
      'localizes a populated budget even when its server name is English',
      (tester) async {
    final response = Completer<String?>();
    await tester.pumpWidget(harness(buildProvider(),
        hidden: false,
        locale: const Locale('fr'),
        loader: () => response.future));
    await tester.pump();
    expect(find.text('Octobre 2026'), findsOneWidget);
    response.complete('token');
    await tester.pumpAndSettle();
    expect(find.text('Octobre 2026'), findsOneWidget);
    expect(find.text('October 2026'), findsNothing);
    expect(find.textContaining('000,00'), findsWidgets);
  });

  testWidgets('formats the month in Swedish without extra date setup',
      (tester) async {
    await pumpScreen(
      tester,
      buildProvider(budgets: []),
      locale: const Locale('sv'),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Oktober 2026'), findsOneWidget);
    expect(find.textContaining('oktober 2026'), findsOneWidget);
  });

  testWidgets('month without a budget shows the empty state', (tester) async {
    await pumpScreen(tester, buildProvider(budgets: []));

    expect(find.text('No budget for October 2026'), findsOneWidget);
    expect(find.byType(BudgetCategoryRow), findsNothing);
  });

  testWidgets('previous month loads that month', (tester) async {
    await pumpScreen(tester, buildProvider());

    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();

    expect(find.text('No budget for September 2026'), findsOneWidget);
    final next = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.chevron_right),
    );
    expect(next.onPressed, isNotNull);
  });

  testWidgets('tapping a parent opens its transactions with subcategories',
      (tester) async {
    await pumpScreen(tester, buildProvider());

    await tester.tap(find.text('Food'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final screen = tester.widget<BudgetCategoryTransactionsScreen>(
      find.byType(BudgetCategoryTransactionsScreen),
    );
    expect(screen.categoryIds, [
      'cat_food',
      'cat_groceries',
      'cat_restaurants',
    ]);
    expect(screen.startDate, DateTime(2026, 10, 1));
    expect(screen.endDate, DateTime(2026, 10, 31));
  });

  testWidgets('iOS pull keeps the budget visible through refresh and failure',
      (tester) async {
    final inner = budgetsMockHandler();
    Completer<http.Response>? pending;
    var pendingRequests = 0;
    final provider = BudgetsProvider(
      service: BudgetsService(
        client: MockClient((request) async {
          if (pending case final waiting?) {
            pendingRequests++;
            return waiting.future;
          }
          return inner(request);
        }),
      ),
      clock: () => DateTime(2026, 10, 19),
    );
    await pumpScreen(tester, provider, platform: TargetPlatform.iOS);
    expect(find.text('Budgeted'), findsOneWidget);
    final control = find.byType(CupertinoSliverRefreshControl);
    final spinner = find.descendant(
        of: control, matching: find.byType(CupertinoActivityIndicator));
    final titleSpinner = find.descendant(
        of: find.byType(SureAppBarTitle),
        matching: find.byType(CupertinoActivityIndicator));
    final contentTop = tester.getTopLeft(find.text('Budgeted')).dy;

    pending = Completer<http.Response>();
    final start =
        tester.getTopLeft(find.byType(CustomScrollView)) + const Offset(80, 65);
    await tester.timedDragFrom(
        start, const Offset(0, 360), const Duration(milliseconds: 650));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(seconds: 1));
    expect(pendingRequests, 1);
    expect(spinner, findsOneWidget);
    expect(titleSpinner, findsNothing);
    expect(
        tester.getTopLeft(find.text('Budgeted')).dy, greaterThan(contentTop));
    expect(find.text('Refresh failed'), findsNothing);

    pending.complete(http.Response('{}', 500));
    pending = null;
    await tester.pumpAndSettle();

    expect(spinner, findsNothing);
    expect(find.text('Unable to load data'), findsNothing);
    expect(find.text('Budgeted'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Budgeted')).dy, closeTo(contentTop, 1));
    expect(find.text('Refresh failed'), findsOneWidget);
    expect(find.byTooltip('Try Again'), findsOneWidget);

    await tester.tap(find.byTooltip('Try Again'));
    await tester.pumpAndSettle();
    expect(find.text('Refresh failed'), findsNothing);
  });

  testWidgets('without an access token shows the session-expired state',
      (tester) async {
    await pumpScreen(tester, buildProvider(), loader: () async => null);

    expect(
      find.text('Your session has expired. Please sign in again.'),
      findsOneWidget,
    );
  });

  testWidgets('switching budgets after the session expired says so',
      (tester) async {
    String? token = 'token';
    await pumpScreen(
      tester,
      buildProvider(
        budgets: [
          budgetJson(id: 'budget_oct'),
          budgetJson(id: 'budget_oct_personal', actualCents: 1000),
        ],
      ),
      loader: () async => token,
    );

    token = null;
    await tester.tap(find.byTooltip('Budgets'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CheckedPopupMenuItem<String>, 'Budget 2'));
    await tester.pumpAndSettle();

    expect(
      find.text('Your session has expired. Please sign in again.'),
      findsOneWidget,
    );
  });
}
