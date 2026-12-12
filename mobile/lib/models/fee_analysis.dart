/// Fee overrides for a security's TER and an account's annual wrapper rate.
class FeeRateConfig {
  const FeeRateConfig({
    this.securityTerOverrides = const {},
    this.accountWrapperFees = const {},
  });

  /// Map of UPPERCASE display ticker -> annual TER as decimal (e.g. `0.0020` = 0.20%).
  final Map<String, double> securityTerOverrides;

  /// Map of account ID -> annual wrapper/management fee as decimal (e.g. `0.0060` = 0.60%).
  final Map<String, double> accountWrapperFees;

  FeeRateConfig copyWith({
    Map<String, double>? securityTerOverrides,
    Map<String, double>? accountWrapperFees,
  }) =>
      FeeRateConfig(
        securityTerOverrides: securityTerOverrides ?? this.securityTerOverrides,
        accountWrapperFees: accountWrapperFees ?? this.accountWrapperFees,
      );

  Map<String, dynamic> toJson() => {
        'securityTerOverrides': securityTerOverrides,
        'accountWrapperFees': accountWrapperFees,
      };

  static FeeRateConfig fromJson(Object? raw) {
    if (raw is! Map) return const FeeRateConfig();
    Map<String, double> parseMap(Object? source, {required bool uppercaseKey}) {
      if (source is! Map) return const {};
      final out = <String, double>{};
      for (final entry in source.entries) {
        final key = uppercaseKey
            ? entry.key.toString().trim().toUpperCase()
            : entry.key.toString().trim();
        final value = entry.value is num
            ? (entry.value as num).toDouble()
            : double.tryParse('${entry.value}');
        if (key.isNotEmpty && value != null && value.isFinite && value >= 0) {
          out[key] = value.clamp(0.0, 0.15).toDouble();
        }
      }
      return out;
    }

    return FeeRateConfig(
      securityTerOverrides:
          parseMap(raw['securityTerOverrides'], uppercaseKey: true),
      accountWrapperFees:
          parseMap(raw['accountWrapperFees'], uppercaseKey: false),
    );
  }
}

class FeeBreakdownEntry {
  const FeeBreakdownEntry({
    required this.label,
    required this.amount,
    required this.count,
  });

  final String label;
  final double amount;
  final int count;
}

class RealFeesSummary {
  const RealFeesSummary({
    required this.currency,
    required this.totalFees,
    required this.tradingFees,
    required this.accountFees,
    required this.tradedVolume,
    required this.feeEventCount,
    required this.byAccount,
    required this.bySecurity,
  });

  final String currency;
  final double totalFees;
  final double tradingFees;
  final double accountFees;
  final double tradedVolume;
  final int feeEventCount;
  final List<FeeBreakdownEntry> byAccount;
  final List<FeeBreakdownEntry> bySecurity;

  /// Trading fees divided by total traded volume (0.0..1.0), or null if no volume.
  double? get feeToVolumeRatio =>
      tradedVolume > 0 ? tradingFees / tradedVolume : null;
}

class HoldingOngoingFee {
  const HoldingOngoingFee({
    required this.ticker,
    required this.name,
    required this.value,
    required this.ter,
    required this.annualCost,
    required this.isCustom,
    required this.isKnownDefault,
  });

  final String ticker;
  final String name;
  final double value;
  final double ter;
  final double annualCost;
  final bool isCustom;
  final bool isKnownDefault;

  bool get isHighFee => ter >= 0.005;
}

class AccountWrapperFee {
  const AccountWrapperFee({
    required this.accountId,
    required this.accountName,
    required this.value,
    required this.wrapperRate,
    required this.annualCost,
  });

  final String accountId;
  final String accountName;
  final double value;
  final double wrapperRate;
  final double annualCost;

  bool get isHighFee => wrapperRate >= 0.005;
}

class OngoingFeesSummary {
  const OngoingFeesSummary({
    required this.currency,
    required this.totalInvestedValue,
    required this.weightedTerRate,
    required this.weightedWrapperRate,
    required this.totalAnnualCost,
    required this.holdings,
    required this.accounts,
  });

  final String currency;
  final double totalInvestedValue;
  final double weightedTerRate;
  final double weightedWrapperRate;
  final double totalAnnualCost;
  final List<HoldingOngoingFee> holdings;
  final List<AccountWrapperFee> accounts;

  double get totalWeightedRate =>
      totalInvestedValue > 0 ? totalAnnualCost / totalInvestedValue : 0;

  double get dragStartingCapital =>
      totalInvestedValue > 0 ? totalInvestedValue : 25000.0;

  double get dragCurrentRate =>
      totalInvestedValue > 0 ? totalWeightedRate : 0.0065;
}

class FeeDragPoint {
  const FeeDragPoint({
    required this.yearOffset,
    required this.calendarYear,
    required this.currentFeeValue,
    required this.targetFeeValue,
  });

  final int yearOffset;
  final int calendarYear;
  final double currentFeeValue;
  final double targetFeeValue;

  double get cumulativeLoss => targetFeeValue - currentFeeValue;
}

class FeeDragResult {
  const FeeDragResult({
    required this.points,
    required this.lossAt10Years,
    required this.lossAt20Years,
    required this.lossAt30Years,
    required this.extraFireMonths,
  });

  final List<FeeDragPoint> points;
  final double lossAt10Years;
  final double lossAt20Years;
  final double lossAt30Years;

  /// Extra months required to reach the FIRE target due to the fee gap, or null.
  final int? extraFireMonths;
}
