import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sure_mobile/l10n/app_localizations.dart';
import 'package:sure_mobile/models/wealth_projection.dart';
import 'package:sure_mobile/models/account.dart';
import 'package:sure_mobile/providers/accounts_provider.dart';
import 'package:sure_mobile/providers/privacy_provider.dart';
import 'package:sure_mobile/screens/projections_screen.dart';
import 'package:sure_mobile/services/projection_storage.dart';
import 'package:sure_mobile/theme/sure_theme.dart';

class _ProjectionAccounts extends AccountsProvider {
  @override
  final accounts = [
    Account(
      id: 'portfolio',
      name: 'Portfolio',
      currency: 'EUR',
      balance: '8000',
      cashBalanceCents: 200000,
      classification: 'asset',
      accountType: 'investment',
    ),
    Account(
      id: 'cash',
      name: 'Cash',
      currency: 'EUR',
      balance: '5000',
      classification: 'asset',
      accountType: 'depository',
    ),
  ];
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget buildApp({
    ProjectionInputs? initialInputs,
    PrivacyProvider? privacy,
  }) {
    return ChangeNotifierProvider<PrivacyProvider>.value(
      value: privacy ?? PrivacyProvider(),
      child: MaterialApp(
        theme: SureTheme.light,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ProjectionsScreen(
          currency: 'EUR',
          storage: const ProjectionStorage('test'),
          initialInputs: initialInputs ??
              const ProjectionInputs(
                startingCapital: 50000,
                monthlyContribution: 1000,
                expectedAnnualReturn: 0.07,
                annualInflation: 0.02,
                horizonYears: 20,
                monthlyExpenses: 2000,
              ),
        ),
      ),
    );
  }

  testWidgets('switches across Compound, FIRE, and Monte Carlo tabs',
      (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('Projections & FIRE'), findsOneWidget);
    expect(find.text('Parameters'), findsOneWidget);

    await tester.tap(find.text('FIRE'));
    await tester.pumpAndSettle();
    expect(find.text('FIRE number'), findsOneWidget);
    expect(find.text('Lean FIRE'), findsOneWidget);
    expect(find.text('Coast FIRE'), findsOneWidget);
    expect(find.text('Fat FIRE'), findsOneWidget);

    await tester.tap(find.text('Monte Carlo'));
    await tester.pumpAndSettle();
    expect(find.text('Probability of reaching FIRE'), findsOneWidget);
    expect(find.text('Risk & volatility'), findsOneWidget);
  });

  testWidgets('hides amounts when privacy mode is toggled', (tester) async {
    final privacy = PrivacyProvider();
    await tester.pumpWidget(buildApp(privacy: privacy));
    await tester.pumpAndSettle();

    privacy.toggle();
    await tester.pumpAndSettle();

    expect(find.text('••••'), findsWidgets);
  });

  testWidgets('typing a FIRE assumption stays in the draft until Save',
      (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();
    expect(find.text('Save'), findsNothing);
    final finder = find.byType(Slider).first;
    await tester.ensureVisible(finder);
    tester.widget<Slider>(finder).onChanged!(18000);
    await tester.pumpAndSettle();

    expect(await const ProjectionStorage('test').loadScenarios(), isEmpty);
    await tester.scrollUntilVisible(find.text('Draft'), -200);
    expect(find.text('Draft'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Draft saved');
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Save')));
    await tester.pumpAndSettle();

    expect((await const ProjectionStorage('test').loadScenarios()).single.name,
        'Draft saved');
    expect(find.text('Draft'), findsNothing);
    expect(find.text('Save'), findsNothing);
  });

  testWidgets('saves and switches to a named scenario', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('Save'), findsNothing);
    await tester.tap(find.byTooltip('Scenario actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save scenario'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Optimistic');
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Save')));
    await tester.pumpAndSettle();

    expect(find.text('Optimistic'), findsOneWidget);
  });

  testWidgets('renders French projections and changes capital as a draft on a narrow phone',
      (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
              create: (_) => PrivacyProvider(initialHidden: false)),
          ChangeNotifierProvider<AccountsProvider>(create: (_) => _ProjectionAccounts()),
        ],
        child: MaterialApp(
          theme: SureTheme.light,
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const ProjectionsScreen(
            currency: 'EUR',
            storage: ProjectionStorage('test-fr'),
            initialInputs: ProjectionInputs(
              startingCapital: 50000,
              monthlyContribution: 1000,
              expectedAnnualReturn: 0.07,
              annualInflation: 0.02,
              horizonYears: 20,
              monthlyExpenses: 2000,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pouvoir d’achat actuel'), findsOneWidget);
    expect(find.text('Enregistrer'), findsNothing);
    await tester.tap(find.text('FIRE'));
    await tester.pumpAndSettle();
    final capital = find.text('Capital de départ');
    await tester.scrollUntilVisible(capital, 170);
    await tester.tap(capital);
    await tester.pumpAndSettle();
    final invested = NumberFormat.simpleCurrency(
        locale: 'fr', name: 'EUR', decimalDigits: 0).format(6000);
    expect(find.text('Patrimoine investi · $invested'), findsOneWidget);
    await tester.tap(find.textContaining('Patrimoine net total ·'));
    await tester.pumpAndSettle();
    expect(find.text('Patrimoine net total'), findsOneWidget);
    expect(await const ProjectionStorage('test-fr').loadScenarios(), isEmpty);
    await tester.scrollUntilVisible(find.text('Enregistrer'), -170);
    expect(find.text('Enregistrer'), findsOneWidget);
    await tester.tap(find.text('Monte Carlo'));
    await tester.pumpAndSettle();
    expect(find.text('Capital de départ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
