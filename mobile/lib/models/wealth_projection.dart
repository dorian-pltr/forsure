import 'dart:convert';

/// User-configurable parameters for compound interest, FIRE and Monte Carlo
/// wealth projections.
class ProjectionInputs {
  const ProjectionInputs({
    this.id = defaultScenarioId,
    this.name = '',
    required this.startingCapital,
    required this.monthlyContribution,
    this.expectedAnnualReturn = 0.07,
    this.annualInflation = 0.02,
    this.annualVolatility = 0.15,
    this.horizonYears = 20,
    this.monthlyExpenses = 2000,
    this.safeWithdrawalRate = 0.04,
    this.taxRateOnGains = 0.0,
    this.adjustForInflation = true,
    this.currentAge,
    this.firstContributionMonth,
  });

  static const String defaultScenarioId = 'base';

  final String id;
  final String name;
  final double startingCapital;
  final double monthlyContribution;

  /// Expected nominal annual return as a decimal (e.g. `0.07` = 7%).
  final double expectedAnnualReturn;

  /// Expected annual inflation rate as a decimal (e.g. `0.02` = 2%).
  final double annualInflation;

  /// Annualized portfolio volatility as a decimal (e.g. `0.15` = 15%).
  final double annualVolatility;

  /// Projection horizon in years (1..50).
  final int horizonYears;

  /// Estimated monthly living expenses used for FIRE calculations.
  final double monthlyExpenses;

  /// Annual safe withdrawal rate as a decimal (e.g. `0.04` = 4%).
  final double safeWithdrawalRate;

  /// Optional estimated tax rate on realized investment gains (`0.0`..`0.50`).
  final double taxRateOnGains;

  /// When true, projected values are expressed in today's purchasing power.
  final bool adjustForInflation;

  /// Optional current age to display milestone ages alongside calendar years.
  final int? currentAge;

  final DateTime? firstContributionMonth;

  ProjectionInputs copyWith({
    String? id,
    String? name,
    double? startingCapital,
    double? monthlyContribution,
    double? expectedAnnualReturn,
    double? annualInflation,
    double? annualVolatility,
    int? horizonYears,
    double? monthlyExpenses,
    double? safeWithdrawalRate,
    double? taxRateOnGains,
    bool? adjustForInflation,
    int? currentAge,
    bool clearCurrentAge = false,
    DateTime? firstContributionMonth,
    bool clearFirstContributionMonth = false,
  }) {
    return ProjectionInputs(
      id: id ?? this.id,
      name: name ?? this.name,
      startingCapital: startingCapital ?? this.startingCapital,
      monthlyContribution: monthlyContribution ?? this.monthlyContribution,
      expectedAnnualReturn: expectedAnnualReturn ?? this.expectedAnnualReturn,
      annualInflation: annualInflation ?? this.annualInflation,
      annualVolatility: annualVolatility ?? this.annualVolatility,
      horizonYears: horizonYears ?? this.horizonYears,
      monthlyExpenses: monthlyExpenses ?? this.monthlyExpenses,
      safeWithdrawalRate: safeWithdrawalRate ?? this.safeWithdrawalRate,
      taxRateOnGains: taxRateOnGains ?? this.taxRateOnGains,
      adjustForInflation: adjustForInflation ?? this.adjustForInflation,
      currentAge: clearCurrentAge ? null : (currentAge ?? this.currentAge),
      firstContributionMonth: clearFirstContributionMonth
          ? null
          : firstContributionMonth ?? this.firstContributionMonth,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'startingCapital': startingCapital,
        'monthlyContribution': monthlyContribution,
        'expectedAnnualReturn': expectedAnnualReturn,
        'annualInflation': annualInflation,
        'annualVolatility': annualVolatility,
        'horizonYears': horizonYears,
        'monthlyExpenses': monthlyExpenses,
        'safeWithdrawalRate': safeWithdrawalRate,
        'taxRateOnGains': taxRateOnGains,
        'adjustForInflation': adjustForInflation,
        'currentAge': currentAge,
        if (firstContributionMonth case final month?)
          'firstContributionMonth': month.toIso8601String().substring(0, 7),
      };

  static ProjectionInputs? fromJson(Object? raw) {
    if (raw is! Map) return null;
    double readDouble(String key, double fallback,
        {double min = 0, double? max}) {
      final value = raw[key];
      final parsed =
          value is num ? value.toDouble() : double.tryParse('$value');
      if (parsed == null || !parsed.isFinite) return fallback;
      final clampedMin = parsed < min ? min : parsed;
      return max != null && clampedMin > max ? max : clampedMin;
    }

    int readInt(String key, int fallback,
        {required int min, required int max}) {
      final value = raw[key];
      final parsed = value is int ? value : int.tryParse('$value');
      if (parsed == null) return fallback;
      return parsed.clamp(min, max);
    }

    final rawAge = raw['currentAge'];
    final parsedAge = rawAge is int
        ? rawAge
        : (rawAge == null ? null : int.tryParse('$rawAge'));

    final month = raw['firstContributionMonth'];
    final firstContributionMonth =
        month is String && RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(month)
            ? DateTime.tryParse('$month-01')
            : null;

    return ProjectionInputs(
      id: (raw['id']?.toString().trim().isNotEmpty ?? false)
          ? raw['id'].toString().trim()
          : defaultScenarioId,
      name: raw['name']?.toString() ?? '',
      startingCapital: readDouble('startingCapital', 0, min: 0),
      monthlyContribution: readDouble('monthlyContribution', 500, min: 0),
      expectedAnnualReturn:
          readDouble('expectedAnnualReturn', 0.07, min: -0.20, max: 0.30),
      annualInflation: readDouble('annualInflation', 0.02, min: 0.0, max: 0.15),
      annualVolatility:
          readDouble('annualVolatility', 0.15, min: 0.0, max: 0.60),
      horizonYears: readInt('horizonYears', 20, min: 1, max: 50),
      monthlyExpenses: readDouble('monthlyExpenses', 2000, min: 0),
      safeWithdrawalRate:
          readDouble('safeWithdrawalRate', 0.04, min: 0.01, max: 0.10),
      taxRateOnGains: readDouble('taxRateOnGains', 0.0, min: 0.0, max: 0.60),
      adjustForInflation: raw['adjustForInflation'] is bool
          ? raw['adjustForInflation'] as bool
          : true,
      currentAge: parsedAge?.clamp(15, 95),
      firstContributionMonth: firstContributionMonth,
    );
  }

  String toJsonString() => jsonEncode(toJson());

  @override
  bool operator ==(Object other) =>
      other is ProjectionInputs &&
      other.id == id &&
      other.name == name &&
      other.startingCapital == startingCapital &&
      other.monthlyContribution == monthlyContribution &&
      other.expectedAnnualReturn == expectedAnnualReturn &&
      other.annualInflation == annualInflation &&
      other.annualVolatility == annualVolatility &&
      other.horizonYears == horizonYears &&
      other.monthlyExpenses == monthlyExpenses &&
      other.safeWithdrawalRate == safeWithdrawalRate &&
      other.taxRateOnGains == taxRateOnGains &&
      other.adjustForInflation == adjustForInflation &&
      other.currentAge == currentAge &&
      other.firstContributionMonth == firstContributionMonth;

  @override
  int get hashCode => Object.hash(
        id,
        name,
        startingCapital,
        monthlyContribution,
        expectedAnnualReturn,
        annualInflation,
        annualVolatility,
        horizonYears,
        monthlyExpenses,
        safeWithdrawalRate,
        taxRateOnGains,
        adjustForInflation,
        currentAge,
        firstContributionMonth,
      );
}

class ProjectionYearPoint {
  const ProjectionYearPoint({
    required this.yearOffset,
    required this.calendarYear,
    required this.totalValue,
    required this.initialCapitalPart,
    required this.contributionsPart,
    required this.gainsPart,
    required this.annualReturnGenerated,
    required this.annualContribution,
    required this.afterTaxValue,
  });

  final int yearOffset;
  final int calendarYear;
  final double totalValue;
  final double initialCapitalPart;
  final double contributionsPart;
  final double gainsPart;
  final double annualReturnGenerated;
  final double annualContribution;
  final double afterTaxValue;
}

enum FireMilestoneKind { leanFire, coastFire, fire, fatFire }

class FireMilestone {
  const FireMilestone({
    required this.kind,
    required this.targetAmount,
    required this.progress,
    required this.yearsToReach,
    required this.calendarYear,
  });

  final FireMilestoneKind kind;
  final double targetAmount;

  /// Current progress toward [targetAmount] (0.0 .. unbounded when exceeded).
  final double progress;

  /// Fractional years until reached (0.0 if already reached, null if beyond cap).
  final double? yearsToReach;
  final int? calendarYear;

  bool get isReached => targetAmount > 0 && progress >= 1.0;
}

class CompoundProjectionResult {
  const CompoundProjectionResult({
    required this.points,
    required this.finalValue,
    required this.finalAfterTaxValue,
    required this.totalContributions,
    required this.totalGains,
    required this.gainsShare,
    required this.inflectionYearOffset,
    required this.fireTarget,
    required this.fireProgress,
    required this.yearsToFire,
    required this.fireCalendarYear,
    required this.milestones,
    required this.monthlyPassiveIncomeAtHorizon,
    required this.currentMonthlyPassiveIncome,
    required this.effectiveAnnualRate,
  });

  final List<ProjectionYearPoint> points;
  final double finalValue;
  final double finalAfterTaxValue;

  /// Starting capital + cumulative contributions (in the active display basis).
  final double totalContributions;
  final double totalGains;

  /// Fraction of [finalValue] coming from compound gains (0.0..1.0).
  final double gainsShare;

  /// First year where annual compound gains exceed annual contributions.
  final int? inflectionYearOffset;

  /// Full FIRE target in today's purchasing power (`annualExpenses / SWR`).
  final double fireTarget;
  final double fireProgress;
  final double? yearsToFire;
  final int? fireCalendarYear;
  final List<FireMilestone> milestones;
  final double monthlyPassiveIncomeAtHorizon;
  final double currentMonthlyPassiveIncome;
  final double effectiveAnnualRate;
}

class MonteCarloResult {
  const MonteCarloResult({
    required this.simulations,
    required this.calendarYears,
    required this.p10Series,
    required this.p25Series,
    required this.p50Series,
    required this.p75Series,
    required this.p90Series,
    required this.fireSuccessProbability,
  });

  final int simulations;
  final List<int> calendarYears;
  final List<double> p10Series;
  final List<double> p25Series;
  final List<double> p50Series;
  final List<double> p75Series;
  final List<double> p90Series;

  /// Share of simulated trajectories reaching FIRE target by the horizon
  /// (in today's purchasing power), or null when monthly expenses are zero.
  final double? fireSuccessProbability;

  double get p10Final => p10Series.isEmpty ? 0 : p10Series.last;
  double get p50Final => p50Series.isEmpty ? 0 : p50Series.last;
  double get p90Final => p90Series.isEmpty ? 0 : p90Series.last;
}
