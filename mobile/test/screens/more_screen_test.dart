import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sure_mobile/l10n/app_localizations.dart';
import 'package:sure_mobile/screens/more_screen.dart';
import 'package:sure_mobile/theme/sure_theme.dart';
import 'package:sure_mobile/widgets/sure_list_group.dart';

void main() {
  testWidgets('More navigation does not paraphrase its destinations',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        theme: SureTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const MoreScreen(),
      ),
    );

    expect(find.byType(SureListRow), findsNWidgets(5));
    expect(find.text('Consulter les variations mensuelles par compte'),
        findsNothing);
    expect(find.text('Revenus, dépenses et épargne par catégorie'),
        findsNothing);
    expect(find.text('Intérêts composés, FIRE & Monte Carlo'), findsNothing);
    expect(find.text('Frais payés, TER des ETF & impact composé'),
        findsNothing);
  });
}
