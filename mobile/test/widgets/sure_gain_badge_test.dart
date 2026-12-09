import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sure_mobile/l10n/app_localizations.dart';
import 'package:sure_mobile/theme/sure_tokens.dart';
import 'package:sure_mobile/widgets/sure_gain_badge.dart';

void main() {
  testWidgets('a gain badge localizes signs, colors and privacy',
      (tester) async {
    Future<void> pump({required bool hidden}) => tester.pumpWidget(MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SureGainBadge(
              amount: 5.25,
              currency: 'EUR',
              percent: -0.01,
              note: 'Jours rapprochés uniquement',
              hidden: hidden,
            ),
          ),
        ));

    await pump(hidden: false);
    final text = find.descendant(
        of: find.byType(SureGainBadge), matching: find.byType(Text));
    final span = tester.widget<Text>(text).textSpan! as TextSpan;
    final parts = span.children!.cast<TextSpan>();
    expect(span.toPlainText().replaceAll('\u00a0', ' '), '+5,25 € / -1,00 %');
    expect(parts.first.style!.color, SureTokens.light.success);
    expect(parts.last.style!.color, SureTokens.light.destructive);
    expect(find.byTooltip('Jours rapprochés uniquement'), findsOneWidget);

    await pump(hidden: true);
    expect(tester.widget<Text>(text).textSpan!.toPlainText(), '••••');
    expect(find.byTooltip('Jours rapprochés uniquement'), findsNothing);
  });
}
