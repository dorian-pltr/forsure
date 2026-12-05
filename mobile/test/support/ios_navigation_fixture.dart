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
  static const labels = ['Accueil', 'Activité', 'Investir', 'Budget', 'Plus'];
  bool floating = false;
  int tab = 0;
  String scope = 'Ensemble';
  @override
  Widget build(BuildContext context) => Scaffold(
        extendBody: floating,
        body: tab == 0
            ? ListView.builder(
                itemCount: 20,
                itemBuilder: (_, i) => Container(
                    height: 72,
                    color: i.isEven
                        ? const Color(0xff184567)
                        : const Color(0xff245573),
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text(i == 0 ? 'Portefeuille démo' : 'Position $i')))
            : Center(
                child: tab != 2
                    ? Text('Section ${labels[tab]}')
                    : SureSelectField<String>(
                        value: scope,
                        decoration:
                            const InputDecoration(labelText: 'Périmètre'),
                        items: const [
                          SureOption(value: 'Ensemble', label: 'Ensemble'),
                          SureOption(value: 'Crypto', label: 'Crypto')
                        ],
                        onChanged: (v) => setState(() => scope = v))),
        bottomNavigationBar: SureIosTabBar(
            labels: labels,
            symbols: const [
              'house',
              'list.bullet.rectangle',
              'chart.line.uptrend.xyaxis',
              'chart.pie',
              'ellipsis'
            ],
            selected: tab,
            onFloatingChanged: (value) => setState(() => floating = value),
            onChanged: (v) => setState(() => tab = v),
            fallback: const Text('Flutter fallback')),
      );
}
