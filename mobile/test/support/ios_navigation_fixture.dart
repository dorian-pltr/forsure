import 'package:flutter/material.dart';
import 'package:sure_mobile/widgets/sure_ios_tab_bar.dart';
import 'package:sure_mobile/widgets/sure_select_field.dart';

/// Offline entry point used only by the iOS simulator UI test.
void main() {
  WidgetsFlutterBinding.ensureInitialized().ensureSemantics();
  runApp(MaterialApp(theme: ThemeData.dark(), home: const _Fixture()));
}

class _Fixture extends StatefulWidget {
  const _Fixture();
  @override
  State<_Fixture> createState() => _FixtureState();
}

class _FixtureState extends State<_Fixture> {
  int tab = 0;
  String scope = 'Ensemble';
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
            child: tab == 0
                ? const Text('Portefeuille démo')
                : SureSelectField<String>(
                    value: scope,
                    decoration: const InputDecoration(labelText: 'Périmètre'),
                    items: const [
                      SureOption(value: 'Ensemble', label: 'Ensemble'),
                      SureOption(value: 'Crypto', label: 'Crypto')
                    ],
                    onChanged: (v) => setState(() => scope = v))),
        bottomNavigationBar: SureIosTabBar(
            labels: const [
              'Accueil',
              'Activité',
              'Investir',
              'Budget',
              'Plus'
            ],
            symbols: const [
              'house',
              'list.bullet.rectangle',
              'chart.line.uptrend.xyaxis',
              'chart.pie',
              'ellipsis'
            ],
            selected: tab,
            onChanged: (v) => setState(() => tab = v),
            fallback: const Text('Flutter fallback')),
      );
}
