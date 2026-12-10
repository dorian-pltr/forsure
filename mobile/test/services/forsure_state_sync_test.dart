import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sure_mobile/models/wealth_projection.dart';
import 'package:sure_mobile/services/forsure_state_sync.dart';

void main() {
  const server = 'https://sure.invalid';
  const cacheKey = 'forsure_preferences.$server.owner';
  const legacyKey = 'investment_targets.$server.owner';
  Map<String, dynamic> state(
          Map<String, int> revisions, Map<String, int> targets) =>
      {
        'schema_version': 1,
        'section_revisions': revisions,
        'targets': targets,
        'projections': [],
        'fee_config': {'securityTerOverrides': {}, 'accountWrapperFees': {}},
      };
  ForSurePreferences client(MockClient mock) {
    final prefs = ForSurePreferences(
      baseUrl: server,
      identity: 'owner',
      sessionActive: () => true,
      accessToken: () async => 'test-only',
      client: mock,
    );
    addTearDown(prefs.dispose);
    addTearDown(mock.close);
    return prefs;
  }

  http.Response ok(Map<String, dynamic> value) =>
      http.Response(jsonEncode(value), 200);

  TestWidgetsFlutterBinding.ensureInitialized();

  test('connection replaces even a populated cache with a cleared section',
      () async {
    SharedPreferences.setMockInitialValues({
      cacheKey: jsonEncode(state({'targets': 1}, {'ABC': 100})),
      legacyKey: 'OLD=100',
    });
    final prefs = client(MockClient((request) async {
      expect(request.method, 'GET');
      return ok(state({'targets': 2}, {}));
    }));
    await prefs.refresh();
    final local = await SharedPreferences.getInstance();
    expect(prefs.state.targets, isEmpty);
    expect(prefs.state.revision(ForSureSection.targets), 2);
    expect(jsonDecode(local.getString(cacheKey)!)['targets'], {});
    expect(local.containsKey(legacyKey), isFalse);
  });

  test('the synchronized snapshot decodes FIRE assumptions and fee overrides',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = client(MockClient((request) async {
      expect(request.url.path, '/api/v1/forsure_state');
      return ok({
        ...state({'projections': 1, 'fee_config': 2}, {}),
        'projections': [
          const ProjectionInputs(
                  id: 'plan', startingCapital: 50000, monthlyContribution: 500)
              .toJson()
        ],
        'fee_config': {
          'securityTerOverrides': {'ABC': 0.002},
          'accountWrapperFees': {'demo': 0.005}
        },
      });
    }));
    await prefs.refresh();
    expect(prefs.state.projections.single.startingCapital, 50000);
    expect(prefs.state.feeConfig.securityTerOverrides, {'ABC': 0.002});
    expect(prefs.state.feeConfig.accountWrapperFees, {'demo': 0.005});
  });

  test('a server without the add-on still stores local-only settings',
      () async {
    SharedPreferences.setMockInitialValues({legacyKey: 'OLD=100'});
    final prefs = client(MockClient((request) async {
      expect(request.method, 'GET');
      return http.Response('', 404);
    }));
    await prefs.refresh();
    expect(
        await prefs.save(ForSureSection.targets, {'DEMO': 100},
            expectedRevision: 0),
        ForSureSaveResult.saved);
    expect(prefs.state.targets, {'DEMO': 100});
    final local = await SharedPreferences.getInstance();
    expect(jsonDecode(local.getString(cacheKey)!)['local_only'], isTrue);
  });

  test('legacy values initialize only sections the server has never saved',
      () async {
    SharedPreferences.setMockInitialValues({legacyKey: 'ABC=100'});
    final prefs = client(MockClient((request) async {
      if (request.method == 'GET') return ok(state({'projections': 3}, {}));
      expect(request.headers['content-type'], contains('application/json'));
      expect(jsonDecode(request.body), {
        'targets': {'ABC': 100},
        'if_section_revisions': {'targets': 0},
      });
      return ok(state({'targets': 1, 'projections': 3}, {'ABC': 100}));
    }));
    await prefs.refresh();
    expect(prefs.state.targets, {'ABC': 100});
    expect(prefs.state.revision(ForSureSection.projections), 3);
  });

  test('an offline save preserves the confirmed cache and reconnect reloads it',
      () async {
    SharedPreferences.setMockInitialValues({
      cacheKey: jsonEncode(state({'targets': 2}, {'ABC': 100})),
    });
    var online = false;
    final prefs = client(MockClient((request) async {
      if (!online) throw http.ClientException('offline');
      expect(request.method, 'GET');
      return ok(state({'targets': 3}, {'XYZ': 100}));
    }));
    await prefs.refresh();
    expect(
        await prefs.save(ForSureSection.targets, {'DEMO': 100},
            expectedRevision: 2),
        ForSureSaveResult.unavailable);
    expect(prefs.state.targets, {'ABC': 100});
    online = true;
    await prefs.refresh();
    expect(prefs.state.targets, {'XYZ': 100});
  });

  test(
      'accepted changes update the cache and a stale save refreshes the winner',
      () async {
    SharedPreferences.setMockInitialValues({});
    var current = state({'targets': 2}, {'ABC': 100});
    final prefs = client(MockClient((request) async {
      if (request.method == 'GET') return ok(current);
      final patch = jsonDecode(request.body) as Map<String, dynamic>;
      expect(patch.keys, unorderedEquals(['targets', 'if_section_revisions']));
      if (patch['if_section_revisions']['targets'] !=
          current['section_revisions']['targets']) {
        return http.Response('{}', 409);
      }
      current = state({'targets': 3}, {'DEMO': 100});
      return ok(current);
    }));
    await prefs.refresh();
    expect(
        await prefs.save(ForSureSection.targets, {'DEMO': 100},
            expectedRevision: 2),
        ForSureSaveResult.saved);
    expect(prefs.state.targets, {'DEMO': 100});
    current = state({'targets': 4}, {'XYZ': 100});
    expect(
        await prefs.save(ForSureSection.targets, {'ABC': 100},
            expectedRevision: 3),
        ForSureSaveResult.conflict);
    expect(prefs.state.targets, {'XYZ': 100});
  });
}
