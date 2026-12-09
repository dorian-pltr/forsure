import 'package:flutter_test/flutter_test.dart';
import 'package:sure_mobile/models/fee_analysis.dart';
import 'package:sure_mobile/services/fee_analysis_engine.dart';

void main() {
  group('FeeAnalysisEngine.aggregateRealFees', () {
    test('sums trade and bank fees and ranks accounts & securities', () {
      final summary = FeeAnalysisEngine.aggregateRealFees(
        currency: 'EUR',
        trades: const [
          (accountName: 'IBKR PEA', ticker: 'DCAM.PA', fee: 1.50, tradeAmount: 1000),
          (accountName: 'OKX', ticker: 'CRYPTO:BTC', fee: 4.00, tradeAmount: 500),
          (accountName: 'IBKR PEA', ticker: 'LQQ.PA', fee: 2.50, tradeAmount: 1500),
        ],
        feeTransactions: const [
          (accountName: 'Fortuneo', label: 'fees', feeAmount: 12.00),
        ],
      );

      expect(summary.tradingFees, closeTo(8.0, 1e-6));
      expect(summary.accountFees, closeTo(12.0, 1e-6));
      expect(summary.totalFees, closeTo(20.0, 1e-6));
      expect(summary.tradedVolume, closeTo(3000.0, 1e-6));
      expect(summary.feeToVolumeRatio, closeTo(8.0 / 3000.0, 1e-9));
      expect(summary.byAccount.first.label, 'Fortuneo');
      expect(summary.bySecurity.first.label, 'BTC');
    });
  });

  group('FeeAnalysisEngine.analyzeOngoing', () {
    test('resolves built-in ETF TERs, custom overrides, and wrapper fees', () {
      const config = FeeRateConfig(
        securityTerOverrides: {'DCAM': 0.0025},
        accountWrapperFees: {'av1': 0.0060},
      );

      final summary = FeeAnalysisEngine.analyzeOngoing(
        currency: 'EUR',
        holdings: const [
          (ticker: 'DCAM.PA', name: 'Amundi World', value: 10000),
          (ticker: 'LQQ', name: 'Amundi Nasdaq 2x', value: 10000),
          (ticker: 'CRYPTO:BTC', name: 'Bitcoin', value: 5000),
        ],
        accounts: const [
          (accountId: 'pea1', accountName: 'PEA', value: 20000),
          (accountId: 'av1', accountName: 'Assurance Vie', value: 5000),
        ],
        config: config,
      );

      // TER costs: DCAM 10000*0.25% = 25, LQQ 10000*0.60% = 60, BTC = 0 -> 85 / 25000 = 0.34%
      expect(summary.weightedTerRate, closeTo(85 / 25000, 1e-9));
      // Wrapper cost: av1 5000*0.60% = 30 -> 30 / 25000 = 0.12%
      expect(summary.weightedWrapperRate, closeTo(30 / 25000, 1e-9));
      expect(summary.totalAnnualCost, closeTo(115, 1e-6));
      expect(
        summary.holdings.firstWhere((h) => h.ticker == 'DCAM').isCustom,
        isTrue,
      );
      expect(
        summary.holdings.firstWhere((h) => h.ticker == 'LQQ').isHighFee,
        isTrue,
      );
    });
  });

  group('FeeAnalysisEngine.simulateFeeDrag', () {
    test('computes growing compounded fee loss and extra FIRE months', () {
      final result = FeeAnalysisEngine.simulateFeeDrag(
        startingCapital: 50000,
        monthlyContribution: 1000,
        grossAnnualReturn: 0.08,
        currentFeeRate: 0.012,
        targetFeeRate: 0.002,
        horizonYears: 30,
        fireTarget: 600000,
        startYear: 2026,
      );

      expect(result.points.length, 31);
      expect(result.lossAt10Years, greaterThan(0));
      expect(result.lossAt20Years, greaterThan(result.lossAt10Years));
      expect(result.lossAt30Years, greaterThan(result.lossAt20Years));
      expect(result.extraFireMonths, isNotNull);
      expect(result.extraFireMonths!, greaterThan(0));
    });
  });
}
