import 'dart:math' as math;

/// One holding's current weight, target weight, and suggested trade amount.
class RebalanceAllocationItem {
  const RebalanceAllocationItem({
    required this.ticker,
    required this.currentValue,
    required this.currentWeight,
    required this.targetPercent,
    required this.deltaPercent,
    required this.tradeAmount,
    required this.postValue,
    required this.postWeight,
  });

  final String ticker;
  final double currentValue;

  /// Current portfolio share (0.0..1.0).
  final double currentWeight;

  /// Target share in percentage points (0..100).
  final double targetPercent;

  /// Current weight minus target weight in percentage points.
  final double deltaPercent;

  /// Positive = buy, negative = trim/sell (always >= 0 in buy-only mode).
  final double tradeAmount;
  final double postValue;

  /// Resulting portfolio share after executing [tradeAmount] (0.0..1.0).
  final double postWeight;
}

class RebalancePlan {
  const RebalancePlan({
    required this.totalBefore,
    required this.contribution,
    required this.totalAfter,
    required this.buyOnly,
    required this.items,
  });

  final double totalBefore;
  final double contribution;
  final double totalAfter;
  final bool buyOnly;
  final List<RebalanceAllocationItem> items;
}

class ConcentrationSummary {
  const ConcentrationSummary({
    required this.totalValue,
    required this.holdingCount,
    required this.top1Label,
    required this.top1Weight,
    required this.top3Weight,
    required this.cryptoWeight,
    required this.investmentsWeight,
    required this.hhi,
  });

  final double totalValue;
  final int holdingCount;
  final String? top1Label;
  final double top1Weight;
  final double top3Weight;
  final double cryptoWeight;
  final double investmentsWeight;

  /// Herfindahl-Hirschman Index (0..1; higher = more concentrated).
  final double hhi;

  bool get highSingleConcentration => holdingCount > 1 && top1Weight >= 0.35;
  bool get highTop3Concentration => holdingCount > 3 && top3Weight >= 0.75;
}

/// Pure Dart Smart DCA Rebalancing & portfolio concentration calculator.
class RebalancingEngine {
  const RebalancingEngine._();

  /// Computes how to allocate [contribution] across [currentValues] to move
  /// toward [targetsPercent] (map of UPPERCASE ticker -> 0..100 summing to 100).
  ///
  /// When [buyOnly] is true, uses exact water-filling so no asset is sold and
  /// the entire [contribution] goes to underweight holdings.
  static RebalancePlan compute({
    required Map<String, double> currentValues,
    required Map<String, double> targetsPercent,
    required double contribution,
    bool buyOnly = true,
    int? minorUnitScale,
  }) {
    final positiveContribution = math.max(0.0, contribution);
    final safeContribution = buyOnly && minorUnitScale != null
        ? (positiveContribution * minorUnitScale).round() / minorUnitScale
        : positiveContribution;
    final normalizedValues = <String, double>{};
    for (final entry in currentValues.entries) {
      final key = entry.key.trim().toUpperCase();
      if (key.isEmpty) continue;
      normalizedValues[key] =
          (normalizedValues[key] ?? 0) + math.max(0.0, entry.value);
    }
    final normalizedTargets = <String, double>{};
    for (final entry in targetsPercent.entries) {
      final key = entry.key.trim().toUpperCase();
      if (key.isEmpty || entry.value < 0) continue;
      normalizedTargets[key] = entry.value;
    }

    final tickers = {
      ...normalizedValues.keys,
      ...normalizedTargets.keys,
    }.toList();

    final totalBefore = normalizedValues.values.fold(0.0, (a, b) => a + b);
    final totalAfter = totalBefore + safeContribution;

    final trades = <String, double>{for (final t in tickers) t: 0.0};

    if (totalAfter > 0 && normalizedTargets.isNotEmpty) {
      final targetSum = normalizedTargets.values.fold(0.0, (a, b) => a + b);
      if (targetSum > 0) {
        if (!buyOnly) {
          for (final t in tickers) {
            final cur = normalizedValues[t] ?? 0.0;
            final w = (normalizedTargets[t] ?? 0.0) / targetSum;
            trades[t] = w * totalAfter - cur;
          }
        } else if (safeContribution > 0) {
          // Exact water-filling on targeted assets: find largest active subset
          // S of targeted assets where desired_i = w_i * P - v_i >= 0.
          final active = <String>[
            for (final t in normalizedTargets.keys)
              if ((normalizedTargets[t] ?? 0.0) > 0) t,
          ];
          while (active.isNotEmpty) {
            final activeWeightSum = active.fold(
              0.0,
              (sum, t) => sum + (normalizedTargets[t] ?? 0.0) / targetSum,
            );
            final activeValueSum = active.fold(
              0.0,
              (sum, t) => sum + (normalizedValues[t] ?? 0.0),
            );
            final pool = activeValueSum + safeContribution;
            final overweight = <String>[];
            for (final t in active) {
              final w =
                  ((normalizedTargets[t] ?? 0.0) / targetSum) / activeWeightSum;
              final desired = w * pool - (normalizedValues[t] ?? 0.0);
              if (desired < -1e-9) {
                overweight.add(t);
              }
            }
            if (overweight.isEmpty) {
              for (final t in active) {
                final w = ((normalizedTargets[t] ?? 0.0) / targetSum) /
                    activeWeightSum;
                final buy = math.max(
                  0.0,
                  w * pool - (normalizedValues[t] ?? 0.0),
                );
                trades[t] = buy;
              }
              break;
            }
            active.removeWhere(overweight.contains);
          }
        }
      }
    }

    if (buyOnly && minorUnitScale != null && trades.values.any((v) => v > 0)) {
      final rounded = _apportion(
        (safeContribution * minorUnitScale).round(),
        trades,
      );
      for (final entry in rounded.entries) {
        trades[entry.key] = entry.value / minorUnitScale;
      }
    }

    final items = <RebalanceAllocationItem>[
      for (final t in tickers)
        () {
          final cur = normalizedValues[t] ?? 0.0;
          final targetPct = normalizedTargets[t] ?? 0.0;
          final curWeight = totalBefore > 0 ? cur / totalBefore : 0.0;
          final trade = trades[t] ?? 0.0;
          final post = math.max(0.0, cur + trade);
          final postWeight = totalAfter > 0 ? post / totalAfter : 0.0;
          return RebalanceAllocationItem(
            ticker: t,
            currentValue: cur,
            currentWeight: curWeight,
            targetPercent: targetPct,
            deltaPercent: curWeight * 100 - targetPct,
            tradeAmount: trade,
            postValue: post,
            postWeight: postWeight,
          );
        }(),
    ]..sort((a, b) {
        final byTrade = b.tradeAmount.abs().compareTo(a.tradeAmount.abs());
        if (byTrade != 0) return byTrade;
        return b.targetPercent.compareTo(a.targetPercent);
      });

    return RebalancePlan(
      totalBefore: totalBefore,
      contribution: safeContribution,
      totalAfter: totalAfter,
      buyOnly: buyOnly,
      items: items,
    );
  }

  /// Allocates new cash across policy envelopes, then across positive
  /// security shortfalls. Account balances here include cash already inside
  /// the envelope. Amounts are in minor units, with no sale or withdrawal.
  static ({
    Map<String, int> envelopes,
    Map<String, int> buys,
  }) allocateEnvelopes({
    required Map<String, int> holdings,
    required Map<String, double> targets,
    required Map<String, List<String>> groups,
    required Map<String, int> balances,
    required int contribution,
  }) {
    final symbols = groups.values.expand((symbols) => symbols).toList();
    final targetSum = targets.values.fold(0.0, (a, b) => a + b);
    if (contribution < 0 ||
        groups.keys.toSet().difference(balances.keys.toSet()).isNotEmpty ||
        symbols.toSet().length != targets.length ||
        symbols.length != targets.length ||
        !symbols.every(targets.containsKey) ||
        targets.values.any((value) => !value.isFinite || value < 0) ||
        (targetSum - 100).abs() > 0.0001) {
      throw ArgumentError('Invalid policy envelopes or targets');
    }
    final future = balances.values.fold(contribution, (a, b) => a + b);
    double shortfall(String symbol) =>
        (targets[symbol]! / 100) * future - (holdings[symbol] ?? 0);
    final deficits = <String, double>{
      for (final entry in groups.entries)
        entry.key: math.max(
          0.0,
          entry.value.fold(0.0, (sum, key) => sum + targets[key]!) /
                  100 *
                  future -
              balances[entry.key]!,
        ),
    };
    final envelopes = _apportion(
      contribution,
      deficits,
      tieOrder: groups.keys.toList(),
    );
    return (
      envelopes: envelopes,
      buys: {
        for (final entry in groups.entries)
          ..._apportion(envelopes[entry.key]!, {
            for (final symbol in entry.value)
              symbol: math.max(0.0, shortfall(symbol)),
          }),
      },
    );
  }

  static Map<String, int> _apportion(int total, Map<String, double> weights,
      {List<String>? tieOrder}) {
    final sum = weights.values.fold(0.0, (a, b) => a + b);
    if (total == 0) return {for (final key in weights.keys) key: 0};
    if (sum <= 0) throw ArgumentError('No positive allocation weight');
    final quotas = weights.map((k, v) => MapEntry(k, total * v / sum));
    final result = quotas.map((k, v) => MapEntry(k, v.floor()));
    final ranks = quotas.keys.toList()
      ..sort((a, b) {
        final order =
            (quotas[b]! - result[b]!).compareTo(quotas[a]! - result[a]!);
        if (order != 0) return order;
        return tieOrder == null
            ? a.compareTo(b)
            : tieOrder.indexOf(a).compareTo(tieOrder.indexOf(b));
      });
    final unassigned = total - result.values.fold<int>(0, (a, b) => a + b);
    for (final key in ranks.take(unassigned)) {
      result[key] = result[key]! + 1;
    }
    return result;
  }

  /// Summarizes portfolio concentration across holdings and asset types.
  static ConcentrationSummary analyzeConcentration({
    required List<({String label, double value})> holdings,
    required double cryptoValue,
    required double investmentsValue,
  }) {
    final positive = holdings.where((h) => h.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = positive.fold(0.0, (sum, h) => sum + h.value);
    if (total <= 0) {
      return const ConcentrationSummary(
        totalValue: 0,
        holdingCount: 0,
        top1Label: null,
        top1Weight: 0,
        top3Weight: 0,
        cryptoWeight: 0,
        investmentsWeight: 0,
        hhi: 0,
      );
    }

    final top1 = positive.first;
    final top3Sum = positive.take(3).fold(0.0, (sum, h) => sum + h.value);
    var hhi = 0.0;
    for (final h in positive) {
      final w = h.value / total;
      hhi += w * w;
    }
    final typeTotal =
        math.max(0.0, cryptoValue) + math.max(0.0, investmentsValue);
    return ConcentrationSummary(
      totalValue: total,
      holdingCount: positive.length,
      top1Label: top1.label,
      top1Weight: top1.value / total,
      top3Weight: top3Sum / total,
      cryptoWeight: typeTotal > 0 ? math.max(0.0, cryptoValue) / typeTotal : 0,
      investmentsWeight:
          typeTotal > 0 ? math.max(0.0, investmentsValue) / typeTotal : 0,
      hhi: hhi,
    );
  }
}
