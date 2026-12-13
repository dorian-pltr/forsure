import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sure_mobile/l10n/app_localizations.dart';
import 'package:sure_mobile/theme/sure_theme.dart';
import 'package:sure_mobile/widgets/sure_app_bar_title.dart';
import 'package:sure_mobile/widgets/sure_spinner.dart';

void main() {
  Future<void> pumpTitle(
    WidgetTester tester, {
    DateTime? updatedAt,
    bool isRefreshing = false,
    bool isStale = false,
    bool refreshFailed = false,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        theme: SureTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          appBar: AppBar(
            title: SureAppBarTitle(
              title: 'Investissements',
              updatedAt: updatedAt,
              isRefreshing: isRefreshing,
              isStale: isStale,
              refreshFailed: refreshFailed,
              onRetry: () {},
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('fresh cache timestamp stays out of the title', (tester) async {
    await pumpTitle(tester, updatedAt: DateTime.now());

    expect(find.text('Investissements'), findsOneWidget);
    expect(find.textContaining('Récupéré'), findsNothing);
    expect(find.byType(SureSpinner), findsNothing);
  });

  testWidgets('loading keeps its spinner and status', (tester) async {
    await pumpTitle(
      tester,
      updatedAt: DateTime.now(),
      isRefreshing: true,
    );

    expect(find.text('Actualisation…'), findsOneWidget);
    expect(find.byType(SureSpinner), findsOneWidget);
  });

  testWidgets('stale data keeps its freshness context', (tester) async {
    await pumpTitle(
      tester,
      updatedAt: DateTime.now().subtract(const Duration(minutes: 3)),
      isStale: true,
    );

    expect(find.textContaining('Récupéré il y a'), findsOneWidget);
    expect(find.byType(SureSpinner), findsNothing);
  });

  testWidgets('refresh failure replaces the normal timestamp', (tester) async {
    await pumpTitle(
      tester,
      updatedAt: DateTime.now(),
      refreshFailed: true,
    );

    expect(find.text('Actualisation impossible'), findsOneWidget);
    expect(find.textContaining('Récupéré'), findsNothing);
  });
}
