import 'dart:math' as math;

import '../models/wealth_projection.dart';

/// Deterministic compound-interest, FIRE and Monte Carlo projection engine.
///
/// Pure Dart with no Flutter dependencies so it can be unit-tested directly
/// and executed inside a background isolate if needed.
class WealthProjectionEngine {
  const WealthProjectionEngine._();

  static const int maxFireSearchYears = 60;
  static const int defaultMonteCarloSimulations = 1000;

  /// Converts a nominal annual rate [nominalRate] into a real annual rate
  /// adjusted for [inflationRate].
  static double realAnnualRate(double nominalRate, double inflationRate) {
    final denominator = 1.0 + inflationRate;
    if (denominator <= 0) return nominalRate;
    return (1.0 + nominalRate) / denominator - 1.0;
  }

  /// Monthly compounding factor equivalent to [annualRate].
  static double monthlyRateFromAnnual(double annualRate) {
    if (annualRate <= -1.0) return -1.0;
    return math.pow(1.0 + annualRate, 1.0 / 12.0).toDouble() - 1.0;
  }

  /// Month zero is the projection's reference month.
  static int monthsUntilContribution(DateTime reference, DateTime first) =>
      math.max(0,
          (first.year - reference.year) * 12 + first.month - reference.month);

  /// Runs the deterministic compound interest and FIRE projection.
  static CompoundProjectionResult project(
    ProjectionInputs inputs, {
    int? startYear,
    int contributionDelayMonths = 0,
  }) {
    final baseYear = startYear ?? DateTime.now().year;
    final horizon = inputs.horizonYears.clamp(1, 50);
    final capital0 = math.max(0.0, inputs.startingCapital);
    final monthlyContrib = math.max(0.0, inputs.monthlyContribution);
    final nominalAnnual = inputs.expectedAnnualReturn;
    final inflation = math.max(0.0, inputs.annualInflation);
    final realAnnual = realAnnualRate(nominalAnnual, inflation);
    final displayAnnual =
        inputs.adjustForInflation ? realAnnual : nominalAnnual;
    final monthlyRate = monthlyRateFromAnnual(displayAnnual);
    final taxRate = inputs.taxRateOnGains.clamp(0.0, 0.60);

    double afterTax(double total, double costBasis) {
      final gain = total - costBasis;
      if (gain <= 0 || taxRate <= 0) return total;
      return total - gain * taxRate;
    }

    final points = <ProjectionYearPoint>[
      ProjectionYearPoint(
        yearOffset: 0,
        calendarYear: baseYear,
        totalValue: capital0,
        initialCapitalPart: capital0,
        contributionsPart: 0,
        gainsPart: 0,
        annualReturnGenerated: 0,
        annualContribution: 0,
        afterTaxValue: capital0,
      ),
    ];

    var balance = capital0;
    var cumulativeContrib = 0.0;
    int? inflectionYear;

    for (var year = 1; year <= horizon; year++) {
      var yearGain = 0.0;
      var yearContrib = 0.0;
      for (var m = 0; m < 12; m++) {
        final contribution = (year - 1) * 12 + m >= contributionDelayMonths
            ? monthlyContrib
            : 0.0;
        final growth = balance * monthlyRate;
        balance = math.max(0.0, balance + growth + contribution);
        yearGain += growth;
        yearContrib += contribution;
      }
      cumulativeContrib += yearContrib;
      final totalBasis = capital0 + cumulativeContrib;
      final gainsPart = balance - totalBasis;

      if (inflectionYear == null &&
          yearContrib > 0 &&
          yearGain >= yearContrib) {
        inflectionYear = year;
      }

      points.add(ProjectionYearPoint(
        yearOffset: year,
        calendarYear: baseYear + year,
        totalValue: balance,
        initialCapitalPart: capital0,
        contributionsPart: cumulativeContrib,
        gainsPart: gainsPart,
        annualReturnGenerated: yearGain,
        annualContribution: yearContrib,
        afterTaxValue: afterTax(balance, totalBasis),
      ));
    }

    final last = points.last;
    final totalContributions = capital0 + cumulativeContrib;
    final totalGains = last.totalValue - totalContributions;
    final gainsShare = last.totalValue > 0
        ? (totalGains / last.totalValue).clamp(0.0, 1.0)
        : 0.0;

    // FIRE math is always anchored in today's purchasing power (real terms).
    final swr = inputs.safeWithdrawalRate.clamp(0.01, 0.10);
    final annualExpenses = math.max(0.0, inputs.monthlyExpenses) * 12.0;
    final fireTarget = annualExpenses > 0 ? annualExpenses / swr : 0.0;
    final leanTarget = fireTarget * 0.75;
    final fatTarget = fireTarget * 1.50;
    final coastTarget = _coastFireTarget(
      fireTarget: fireTarget,
      realAnnualReturn: realAnnual,
      yearsToHorizon: horizon,
    );

    final realMonthlyRate = monthlyRateFromAnnual(realAnnual);
    final yearsToLean = _yearsToTarget(
      startingCapital: capital0,
      monthlyContribution: monthlyContrib,
      contributionDelayMonths: contributionDelayMonths,
      monthlyRate: realMonthlyRate,
      target: leanTarget,
    );
    final yearsToCoast = _yearsToCoastFire(
      startingCapital: capital0,
      monthlyContribution: monthlyContrib,
      contributionDelayMonths: contributionDelayMonths,
      monthlyRate: realMonthlyRate,
      fireTarget: fireTarget,
      realAnnualReturn: realAnnual,
      horizonYears: horizon,
    );
    final yearsToFire = _yearsToTarget(
      startingCapital: capital0,
      monthlyContribution: monthlyContrib,
      contributionDelayMonths: contributionDelayMonths,
      monthlyRate: realMonthlyRate,
      target: fireTarget,
    );
    final yearsToFat = _yearsToTarget(
      startingCapital: capital0,
      monthlyContribution: monthlyContrib,
      contributionDelayMonths: contributionDelayMonths,
      monthlyRate: realMonthlyRate,
      target: fatTarget,
    );

    int? toYear(double? years) =>
        years == null ? null : baseYear + years.ceil();

    double progress(double target) =>
        target > 0 ? (capital0 / target).clamp(0.0, 99.0) : 0.0;

    final milestones = <FireMilestone>[
      FireMilestone(
        kind: FireMilestoneKind.leanFire,
        targetAmount: leanTarget,
        progress: progress(leanTarget),
        yearsToReach: yearsToLean,
        calendarYear: toYear(yearsToLean),
      ),
      FireMilestone(
        kind: FireMilestoneKind.coastFire,
        targetAmount: coastTarget,
        progress: progress(coastTarget),
        yearsToReach: yearsToCoast,
        calendarYear: toYear(yearsToCoast),
      ),
      FireMilestone(
        kind: FireMilestoneKind.fire,
        targetAmount: fireTarget,
        progress: progress(fireTarget),
        yearsToReach: yearsToFire,
        calendarYear: toYear(yearsToFire),
      ),
      FireMilestone(
        kind: FireMilestoneKind.fatFire,
        targetAmount: fatTarget,
        progress: progress(fatTarget),
        yearsToReach: yearsToFat,
        calendarYear: toYear(yearsToFat),
      ),
    ];

    return CompoundProjectionResult(
      points: points,
      finalValue: last.totalValue,
      finalAfterTaxValue: last.afterTaxValue,
      totalContributions: totalContributions,
      totalGains: totalGains,
      gainsShare: gainsShare,
      inflectionYearOffset: inflectionYear,
      fireTarget: fireTarget,
      fireProgress: progress(fireTarget),
      yearsToFire: yearsToFire,
      fireCalendarYear: toYear(yearsToFire),
      milestones: milestones,
      monthlyPassiveIncomeAtHorizon: last.totalValue * swr / 12.0,
      currentMonthlyPassiveIncome: capital0 * swr / 12.0,
      effectiveAnnualRate: displayAnnual,
    );
  }

  /// Runs a log-normal (Geometric Brownian Motion) Monte Carlo simulation
  /// with a deterministic seed so UI sliders stay stable and jitter-free.
  static MonteCarloResult runMonteCarlo(
    ProjectionInputs inputs, {
    int simulations = defaultMonteCarloSimulations,
    int seed = 20261209,
    int? startYear,
    int contributionDelayMonths = 0,
  }) {
    final baseYear = startYear ?? DateTime.now().year;
    final horizon = inputs.horizonYears.clamp(1, 50);
    final runs = simulations.clamp(50, 5000);
    final capital0 = math.max(0.0, inputs.startingCapital);
    final monthlyContrib = math.max(0.0, inputs.monthlyContribution);
    final inflation = math.max(0.0, inputs.annualInflation);
    final realAnnual = realAnnualRate(inputs.expectedAnnualReturn, inflation);
    final displayAnnual =
        inputs.adjustForInflation ? realAnnual : inputs.expectedAnnualReturn;
    final sigma = inputs.annualVolatility.clamp(0.0, 0.60);

    // Log-normal monthly return parameters so E[1 + R_annual] = 1 + displayAnnual.
    final logMeanAnnual =
        math.log(math.max(0.01, 1.0 + displayAnnual)) - 0.5 * sigma * sigma;
    final monthlyMu = logMeanAnnual / 12.0;
    final monthlySigma = sigma / math.sqrt(12.0);

    // FIRE threshold expressed in the same basis as simulated trajectories.
    final swr = inputs.safeWithdrawalRate.clamp(0.01, 0.10);
    final annualExpenses = math.max(0.0, inputs.monthlyExpenses) * 12.0;
    final realFireTarget = annualExpenses > 0 ? annualExpenses / swr : 0.0;
    final horizonFireTarget = inputs.adjustForInflation
        ? realFireTarget
        : realFireTarget * math.pow(1.0 + inflation, horizon).toDouble();

    // Matrix: yearlySnapshots[year][run].
    final yearlySnapshots = List<List<double>>.generate(
      horizon + 1,
      (year) => List<double>.filled(runs, year == 0 ? capital0 : 0.0),
    );

    final rng = math.Random(seed);
    var fireSuccesses = 0;

    for (var s = 0; s < runs; s++) {
      var balance = capital0;
      for (var year = 1; year <= horizon; year++) {
        for (var m = 0; m < 12; m++) {
          final z = _nextGaussian(rng);
          final factor = math.exp(monthlyMu + monthlySigma * z);
          final contribution = (year - 1) * 12 + m >= contributionDelayMonths
              ? monthlyContrib
              : 0.0;
          balance = math.max(0.0, balance * factor + contribution);
        }
        yearlySnapshots[year][s] = balance;
      }
      if (horizonFireTarget > 0 && balance >= horizonFireTarget) {
        fireSuccesses++;
      }
    }

    final calendarYears = [
      for (var year = 0; year <= horizon; year++) baseYear + year,
    ];
    final p10 = <double>[];
    final p25 = <double>[];
    final p50 = <double>[];
    final p75 = <double>[];
    final p90 = <double>[];

    for (var year = 0; year <= horizon; year++) {
      final slice = yearlySnapshots[year]..sort();
      p10.add(_percentile(slice, 0.10));
      p25.add(_percentile(slice, 0.25));
      p50.add(_percentile(slice, 0.50));
      p75.add(_percentile(slice, 0.75));
      p90.add(_percentile(slice, 0.90));
    }

    return MonteCarloResult(
      simulations: runs,
      calendarYears: calendarYears,
      p10Series: p10,
      p25Series: p25,
      p50Series: p50,
      p75Series: p75,
      p90Series: p90,
      fireSuccessProbability:
          horizonFireTarget > 0 ? fireSuccesses / runs : null,
    );
  }

  static double _coastFireTarget({
    required double fireTarget,
    required double realAnnualReturn,
    required int yearsToHorizon,
  }) {
    if (fireTarget <= 0) return 0;
    if (realAnnualReturn <= 0 || yearsToHorizon <= 0) return fireTarget;
    return fireTarget /
        math.pow(1.0 + realAnnualReturn, yearsToHorizon).toDouble();
  }

  static double? _yearsToTarget({
    required double startingCapital,
    required double monthlyContribution,
    required int contributionDelayMonths,
    required double monthlyRate,
    required double target,
  }) {
    if (target <= 0) return null;
    if (startingCapital >= target) return 0.0;
    if (monthlyContribution <= 0 && monthlyRate <= 0) return null;

    var balance = startingCapital;
    const maxMonths = maxFireSearchYears * 12;
    for (var month = 1; month <= maxMonths; month++) {
      final contribution =
          month > contributionDelayMonths ? monthlyContribution : 0.0;
      balance = math.max(0.0, balance * (1.0 + monthlyRate) + contribution);
      if (balance >= target) {
        return month / 12.0;
      }
    }
    return null;
  }

  /// Years until the portfolio reaches the Coast FIRE threshold needed to
  /// coast to [fireTarget] by [horizonYears] with zero further contributions.
  static double? _yearsToCoastFire({
    required double startingCapital,
    required double monthlyContribution,
    required int contributionDelayMonths,
    required double monthlyRate,
    required double fireTarget,
    required double realAnnualReturn,
    required int horizonYears,
  }) {
    if (fireTarget <= 0) return null;
    final todayCoast = _coastFireTarget(
      fireTarget: fireTarget,
      realAnnualReturn: realAnnualReturn,
      yearsToHorizon: horizonYears,
    );
    if (startingCapital >= todayCoast) return 0.0;
    if (monthlyContribution <= 0 && monthlyRate <= 0) return null;

    var balance = startingCapital;
    final maxMonths = horizonYears * 12;
    for (var month = 1; month <= maxMonths; month++) {
      final contribution =
          month > contributionDelayMonths ? monthlyContribution : 0.0;
      balance = math.max(0.0, balance * (1.0 + monthlyRate) + contribution);
      final remainingYears = (maxMonths - month) / 12.0;
      final neededNow = realAnnualReturn <= 0
          ? fireTarget
          : fireTarget /
              math.pow(1.0 + realAnnualReturn, remainingYears).toDouble();
      if (balance >= neededNow) {
        return month / 12.0;
      }
    }
    return null;
  }

  static double _nextGaussian(math.Random rng) {
    // Box-Muller transform; clamp u1 away from 0 to avoid log(0).
    final u1 = math.max(1e-12, rng.nextDouble());
    final u2 = rng.nextDouble();
    return math.sqrt(-2.0 * math.log(u1)) * math.cos(2.0 * math.pi * u2);
  }

  static double _percentile(List<double> sorted, double q) {
    if (sorted.isEmpty) return 0;
    if (sorted.length == 1) return sorted.first;
    final pos = q * (sorted.length - 1);
    final low = pos.floor();
    final high = pos.ceil();
    if (low == high) return sorted[low];
    final weight = pos - low;
    return sorted[low] * (1.0 - weight) + sorted[high] * weight;
  }
}
