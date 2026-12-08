import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sure_mobile/models/auth_tokens.dart';
import 'package:sure_mobile/services/auth_service.dart';
import 'package:sure_mobile/services/offline_storage_service.dart';

import 'package:sure_mobile/widgets/sure_ios_tab_bar.dart';
import 'package:sure_mobile/widgets/sure_select_field.dart';

const _keychain = FlutterSecureStorage();
const _fixtureMarker = 'sure_ios_storage_fixture';
const _owner = 'https://storage.example.invalid|owner-a';
const _otherOwner = 'https://storage.example.invalid|owner-b';
const _otherServer = 'https://other.example.invalid|owner-a';

Future<void> _seedStorage() async {
  Future<void> queue(String name, String? scope) async {
    await OfflineStorageService(ownerScope: scope).saveTransaction(
      accountId: 'fixture-account',
      name: name,
      date: '2026-02-01',
      amount: '10',
      currency: 'EUR',
      nature: 'expense',
    );
  }

  await queue('legacy fixture', null);
  await queue('owned fixture', _owner);
  await AuthService().storeRefreshedTokens(AuthTokens(
    accessToken: 'fixture-access',
    refreshToken: 'fixture-refresh',
    tokenType: 'Bearer',
    expiresIn: 3600,
    createdAt: DateTime.now().millisecondsSinceEpoch ~/ 1000,
  ));
  await _keychain.write(
      key: 'user_data',
      value: jsonEncode({
        'id': 'owner-a',
        'email': 'fixture@example.invalid',
        'ui_layout': 'dashboard',
        'ai_enabled': false,
      }));
  await _keychain.write(key: _fixtureMarker, value: 'ready');
}

Future<bool> _checkStorage() async {
  final auth = AuthService();
  final token = await auth.getStoredTokens();
  final user = await auth.getStoredUser();
  final legacy = await OfflineStorageService().getPendingTransactions();
  final scoped =
      await OfflineStorageService(ownerScope: _owner).getPendingTransactions();
  final other = await OfflineStorageService(ownerScope: _otherOwner)
      .getPendingTransactions();
  final otherServer = await OfflineStorageService(ownerScope: _otherServer)
      .getPendingTransactions();
  return token?.accessToken == 'fixture-access' &&
      user?.id == 'owner-a' &&
      legacy.any((row) => row.name == 'legacy fixture') &&
      scoped.isNotEmpty &&
      scoped.every((row) => row.name == 'owned fixture') &&
      other.isEmpty &&
      otherServer.isEmpty;
}

/// Offline entry point used only by the iOS simulator UI test.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized().ensureSemantics();
  String? storage;
  try {
    if (await _keychain.read(key: _fixtureMarker) == 'ready') {
      storage = await _checkStorage()
          ? 'Cache isolé après redémarrage'
          : 'Échec de la vérification du cache';
    }
  } catch (e) {
    storage = 'Échec de la vérification du cache (${e.runtimeType})';
  }
  runApp(
      MaterialApp(theme: ThemeData.dark(), home: _Fixture(storage: storage)));
}

class _Fixture extends StatefulWidget {
  const _Fixture({this.storage});
  final String? storage;
  @override
  State<_Fixture> createState() => _FixtureState();
}

class _FixtureState extends State<_Fixture> {
  static const labels = ['Accueil', 'Activité', 'Investir', 'Budget', 'Plus'];
  bool floating = false;
  int tab = 0;
  String scope = 'Ensemble';
  String? seedStatus;
  @override
  Widget build(BuildContext context) => Scaffold(
        extendBody: floating,
        body: widget.storage != null
            ? Center(child: Text(widget.storage!))
            : tab == 0
                ? ListView.builder(
                    itemCount: 20,
                    itemBuilder: (_, i) => Container(
                        height: 72,
                        color: i.isEven
                            ? const Color(0xff184567)
                            : const Color(0xff245573),
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child:
                            Text(i == 0 ? 'Portefeuille démo' : 'Position $i')))
                : Center(
                    child: tab == 4
                        ? Column(mainAxisSize: MainAxisSize.min, children: [
                            const Text('Section Plus'),
                            TextButton(
                                onPressed: () async {
                                  await _seedStorage();
                                  if (mounted)
                                    setState(() =>
                                        seedStatus = 'Cache de test préparé');
                                },
                                child: const Text('Préparer le cache de test')),
                            if (seedStatus != null) Text(seedStatus!),
                          ])
                        : tab != 2
                            ? Text('Section ${labels[tab]}')
                            : SureSelectField<String>(
                                value: scope,
                                decoration: const InputDecoration(
                                    labelText: 'Périmètre'),
                                items: const [
                                  SureOption(
                                      value: 'Ensemble', label: 'Ensemble'),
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
