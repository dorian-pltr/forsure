import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:sure_mobile/models/wealth_projection.dart';
import 'package:sure_mobile/services/wealth_projection_engine.dart';

void main() {
  group('WealthProjectionEngine.project', () {
    test('computes exact nominal compounding with zero contributions', () {
      const inputs = ProjectionInputs(
        startingCapital: 10000,
        monthlyContribution: 0,
        expectedAnnualReturn: 0.10,
        annualInflation: 0.02,
        horizonYears: 10,
        adjustForInflation: false,
      );

      final result = WealthProjectionEngine.project(inputs, startYear: 2026);

      expect(result.points.length, 11);
      expect(result.points.first.calendarYear, 2026);
      expect(result.points.last.calendarYear, 2036);
      expect(result.finalValue, closeTo(10000 * math.pow(1.10, 10), 1.0));
      expect(result.totalContributions, 10000);
      expect(result.totalGains, closeTo(result.finalValue - 10000, 0.01));
      expect(result.inflectionYearOffset, isNull);
    });

    test('adjusts returns for inflation when adjustForInflation is enabled', () {
      const base = ProjectionInputs(
        startingCapital: 50000,
        monthlyContribution: 1000,
        expectedAnnualReturn: 0.08,
        annualInflation: 0.02,
        horizonYears: 20,
        adjustForInflation: false,
      );
      final nominal = WealthProjectionEngine.project(base, startYear: 2026);
      final real = WealthProjectionEngine.project(
        base.copyWith(adjustForInflation: true),
        startYear: 2026,
      );

      expect(real.finalValue, lessThan(nominal.finalValue));
      expect(real.effectiveAnnualRate, closeTo(1.08 / 1.02 - 1, 1e-9));
    });

    test('detects compound inflection point and applies tax on gains', () {
      const inputs = ProjectionInputs(
        startingCapital: 50000,
        monthlyContribution: 500,
        expectedAnnualReturn: 0.08,
        annualInflation: 0.0,
        horizonYears: 25,
        taxRateOnGains: 0.30,
        adjustForInflation: false,
      );

      final result = WealthProjectionEngine.project(inputs, startYear: 2026);

      expect(result.inflectionYearOffset, isNotNull);
      expect(result.inflectionYearOffset!, greaterThan(0));
      expect(result.inflectionYearOffset!, lessThanOrEqualTo(25));
      expect(
        result.finalAfterTaxValue,
        closeTo(
          result.totalContributions + result.totalGains * 0.70,
          0.01,
        ),
      );
    });

    test('computes FIRE, Lean, Coast and Fat milestones coherently', () {
      const inputs = ProjectionInputs(
        startingCapital: 100000,
        monthlyContribution: 1500,
        expectedAnnualReturn: 0.07,
        annualInflation: 0.02,
        horizonYears: 20,
        monthlyExpenses: 2000,
        safeWithdrawalRate: 0.04,
      );

      final result = WealthProjectionEngine.project(inputs, startYear: 2026);

      // 2000 * 12 / 0.04 = 600,000
      expect(result.fireTarget, closeTo(600000, 0.01));
      expect(result.fireProgress, closeTo(100000 / 600000, 1e-6));
      expect(result.yearsToFire, isNotNull);
      expect(result.yearsToFire!, greaterThan(10));
      expect(result.yearsToFire!, lessThan(25));

      final byKind = {for (final m in result.milestones) m.kind: m};
      expect(byKind[FireMilestoneKind.leanFire]!.targetAmount, closeTo(450000, 0.01));
      expect(byKind[FireMilestoneKind.fire]!.targetAmount, closeTo(600000, 0.01));
      expect(byKind[FireMilestoneKind.fatFire]!.targetAmount, closeTo(900000, 0.01));
      expect(
        byKind[FireMilestoneKind.coastFire]!.targetAmount,
        lessThan(byKind[FireMilestoneKind.fire]!.targetAmount),
      );
      expect(
        byKind[FireMilestoneKind.leanFire]!.yearsToReach!,
        lessThan(byKind[FireMilestoneKind.fire]!.yearsToReach!),
      );
      expect(
        byKind[FireMilestoneKind.fire]!.yearsToReach!,
        lessThan(byKind[FireMilestoneKind.fatFire]!.yearsToReach!),
      );
    });
  });

  group('WealthProjectionEngine.runMonteCarlo', () {
    test('produces deterministic ordered percentile bands and probability', () {
      const inputs = ProjectionInputs(
        startingCapital: 100000,
        monthlyContribution: 1200,
        expectedAnnualReturn: 0.07,
        annualInflation: 0.02,
        annualVolatility: 0.16,
        horizonYears: 20,
        monthlyExpenses: 2000,
        safeWithdrawalRate: 0.04,
      );

      final runA = WealthProjectionEngine.runMonteCarlo(
        inputs,
        simulations: 500,
        startYear: 2026,
      );
      final runB = WealthProjectionEngine.runMonteCarlo(
        inputs,
        simulations: 500,
        startYear: 2026,
      );

      expect(runA.p50Final, equals(runB.p50Final));
      expect(runA.calendarYears.length, 21);
      for (var i = 0; i < runA.calendarYears.length; i++) {
        expect(runA.p10Series[i], lessThanOrEqualTo(runA.p25Series[i]));
        expect(runA.p25Series[i], lessThanOrEqualTo(runA.p50Series[i]));
        expect(runA.p50Series[i], lessThanOrEqualTo(runA.p75Series[i]));
        expect(runA.p75Series[i], lessThanOrEqualTo(runA.p90Series[i]));
      }
      expect(runA.fireSuccessProbability, isNotNull);
      expect(runA.fireSuccessProbability!, inInclusiveRange(0.0, 1.0));
    });
  });

  group('ProjectionInputs serialization', () {
    test('round-trips JSON cleanly', () {
      const original = ProjectionInputs(
        id: 'sc_1',
        name: 'Aggressive',
        startingCapital: 42000,
        monthlyContribution: 1250,
        expectedAnnualReturn: 0.08,
        annualInflation: 0.025,
        annualVolatility: 0.18,
        horizonYears: 18,
        monthlyExpenses: 2200,
        safeWithdrawalRate: 0.035,
        taxRateOnGains: 0.172,
        adjustForInflation: false,
        currentAge: 31,
      );

      final decoded = ProjectionInputs.fromJson(original.toJson());
      expect(decoded, equals(original));
    });
  });
}
