import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sure_mobile/models/fee_analysis.dart';
import 'package:sure_mobile/models/wealth_projection.dart';
import 'package:sure_mobile/services/api_config.dart';
import 'package:sure_mobile/services/forsure_state_sync.dart';

void main() {
  setUp(() {
    ApiConfig.setBaseUrl('https://sure.example.test');
  });

  test('fetchState parses remote targets, projections, and fee_config',
      () async {
    final client = MockClient((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/api/v1/forsure_state');
      return http.Response(
        jsonEncode({
          'schema_version': 1,
          'updated_at': '2026-12-09T12:00:00Z',
          'targets': {'DCAM': 50.0, 'LQQ': 30.0, 'BTC': 20.0},
          'projections': [
            const ProjectionInputs(
              id: 'base',
              name: 'Base',
              startingCapital: 50000,
              monthlyContribution: 1000,
            ).toJson(),
          ],
          'fee_config': {
            'securityTerOverrides': {'DCAM': 0.002},
            'accountWrapperFees': {'acc1': 0.005},
          },
        }),
        200,
      );
    });

    final sync = ForSureStateSync(client: client);
    final state = await sync.fetchState(accessToken: 'tok');

    expect(state, isNotNull);
    expect(state!.targets, {'DCAM': 50.0, 'LQQ': 30.0, 'BTC': 20.0});
    expect(state.projections.length, 1);
    expect(state.projections.first.startingCapital, 50000);
    expect(state.feeConfig.securityTerOverrides['DCAM'], 0.002);
    expect(state.feeConfig.accountWrapperFees['acc1'], 0.005);
  });

  test('pushPatch sends only provided sections and degrades gracefully on 404',
      () async {
    var calls = 0;
    final client = MockClient((request) async {
      calls++;
      if (calls == 1) {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body.keys.toSet(), {'fee_config'});
        return http.Response('{}', 200);
      }
      return http.Response('not found', 404);
    });

    final sync = ForSureStateSync(client: client);
    final ok = await sync.pushPatch(
      accessToken: 'tok',
      feeConfig: const FeeRateConfig(securityTerOverrides: {'LQQ': 0.006}),
    );
    expect(ok, isTrue);

    // 404 caches unsupported server so subsequent calls don't hit network.
    final miss1 = await sync.pushPatch(
      accessToken: 'tok',
      targets: const {'DCAM': 100},
    );
    final miss2 = await sync.pushPatch(
      accessToken: 'tok',
      targets: const {'DCAM': 100},
    );
    expect(miss1, isFalse);
    expect(miss2, isFalse);
    expect(calls, 2);
  });
}
