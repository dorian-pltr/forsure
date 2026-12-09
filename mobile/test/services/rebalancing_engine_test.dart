import 'package:flutter_test/flutter_test.dart';
import 'package:sure_mobile/services/rebalancing_engine.dart';

void main() {
  group('RebalancingEngine.compute', () {
    test('buy-only water-filling allocates entire contribution to underweight lines',
        () {
      final plan = RebalancingEngine.compute(
        currentValues: {'DCAM': 4000, 'LQQ': 5000, 'BTC': 1000},
        targetsPercent: {'DCAM': 50, 'LQQ': 30, 'BTC': 20},
        contribution: 2000,
        buyOnly: true,
      );

      final byTicker = {for (final i in plan.items) i.ticker: i};
      // LQQ is already overweight (5000 vs 3600 target) -> 0 buy, no sell.
      expect(byTicker['LQQ']!.tradeAmount, closeTo(0, 1e-6));
      expect(byTicker['DCAM']!.tradeAmount, greaterThan(0));
      expect(byTicker['BTC']!.tradeAmount, greaterThan(0));
      final totalBought =
          plan.items.fold(0.0, (sum, i) => sum + i.tradeAmount);
      expect(totalBought, closeTo(2000, 1e-6));
      // DCAM and BTC end at exact target ratio 50:20 = 2.5
      expect(
        byTicker['DCAM']!.postValue / byTicker['BTC']!.postValue,
        closeTo(2.5, 1e-6),
      );
    });

    test('full rebalance mode trims overweight holdings and hits exact targets',
        () {
      final plan = RebalancingEngine.compute(
        currentValues: {'DCAM': 4000, 'LQQ': 5000, 'BTC': 1000},
        targetsPercent: {'DCAM': 50, 'LQQ': 30, 'BTC': 20},
        contribution: 2000,
        buyOnly: false,
      );

      final byTicker = {for (final i in plan.items) i.ticker: i};
      // Total after = 12,000 -> DCAM 6000 (+2000), LQQ 3600 (-1400), BTC 2400 (+1400)
      expect(byTicker['DCAM']!.tradeAmount, closeTo(2000, 1e-6));
      expect(byTicker['LQQ']!.tradeAmount, closeTo(-1400, 1e-6));
      expect(byTicker['BTC']!.tradeAmount, closeTo(1400, 1e-6));
      expect(byTicker['DCAM']!.postWeight, closeTo(0.50, 1e-6));
      expect(byTicker['LQQ']!.postWeight, closeTo(0.30, 1e-6));
      expect(byTicker['BTC']!.postWeight, closeTo(0.20, 1e-6));
    });
  });

  group('RebalancingEngine.analyzeConcentration', () {
    test('detects single-position concentration and computes type split', () {
      final summary = RebalancingEngine.analyzeConcentration(
        holdings: const [
          (label: 'LQQ', value: 5000),
          (label: 'DCAM', value: 3000),
          (label: 'BTC', value: 2000),
        ],
        cryptoValue: 2000,
        investmentsValue: 8000,
      );

      expect(summary.top1Label, 'LQQ');
      expect(summary.top1Weight, closeTo(0.50, 1e-6));
      expect(summary.highSingleConcentration, isTrue);
      expect(summary.cryptoWeight, closeTo(0.20, 1e-6));
      expect(summary.investmentsWeight, closeTo(0.80, 1e-6));
    });
  });
}
