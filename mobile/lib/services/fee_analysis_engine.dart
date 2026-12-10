import 'dart:math' as math;

import '../models/fee_analysis.dart';
import 'portfolio_report.dart' show JsonRow, minorScale, moneyValue;

/// Pure Dart fee analytics engine: real paid fees aggregation, ETF/wrapper
/// ongoing cost scanner, and compounded fee-drag simulation.
class FeeAnalysisEngine {
  const FeeAnalysisEngine._();

  /// Built-in reference annual TERs (decimal fractions) for common European,
  /// French PEA/CTO ETFs and spot crypto assets.
  static const Map<String, double> knownEtfsTer = {
    // MSCI World / Global Equity (PEA & CTO)
    'DCAM': 0.0020,
    'WPEA': 0.0025,
    'CW8': 0.0038,
    'EWLD': 0.0045,
    'IWDA': 0.0020,
    'SWDA': 0.0020,
    'VWCE': 0.0022,
    'VWRL': 0.0022,
    'LCWD': 0.0012,
    'MWRD': 0.0012,
    'WRD': 0.0012,
    // Leveraged PEA ETFs
    'LQQ': 0.0060,
    'CL2': 0.0050,
    'LVE': 0.0060,
    'LWLD': 0.0060,
    // US / S&P 500 / Nasdaq
    'ESE': 0.0015,
    'PSP5': 0.0015,
    'PE500': 0.0015,
    'CSPX': 0.0007,
    'SXR8': 0.0007,
    'VUSA': 0.0007,
    'VUAA': 0.0007,
    'EQQQ': 0.0030,
    'UST': 0.0022,
    'PUST': 0.0022,
    'QDVE': 0.0015,
    // Europe / Emerging
    'PAEEM': 0.0020,
    'AEEM': 0.0020,
    'PCEU': 0.0015,
    'MEUD': 0.0007,
    'CAC': 0.0025,
    'C40': 0.0025,
    // Spot crypto (0% ETF TER)
    'BTC': 0.0,
    'ETH': 0.0,
    'SOL': 0.0,
    'USDC': 0.0,
    'USDT': 0.0,
    'BNB': 0.0,
    'XRP': 0.0,
    'ADA': 0.0,
    'DOT': 0.0,
    'AVAX': 0.0,
    'LINK': 0.0,
  };

  /// Normalizes tickers like `DCAM.PA` or `CRYPTO:BTC` for lookup.
  static String normalizeTicker(String raw) {
    final trimmed =
        raw.trim().toUpperCase().replaceFirst(RegExp(r'^CRYPTO:'), '');
    final dotIndex = trimmed.indexOf('.');
    return dotIndex > 0 ? trimmed.substring(0, dotIndex) : trimmed;
  }

  /// Resolves the annual TER for [ticker] and reports provenance.
  static ({double ter, bool isCustom, bool isKnownDefault}) resolveTer(
    String ticker,
    FeeRateConfig config,
  ) {
    final norm = normalizeTicker(ticker);
    if (config.securityTerOverrides.containsKey(norm)) {
      return (
        ter: config.securityTerOverrides[norm]!,
        isCustom: true,
        isKnownDefault: knownEtfsTer.containsKey(norm),
      );
    }
    if (knownEtfsTer.containsKey(norm)) {
      return (
        ter: knownEtfsTer[norm]!,
        isCustom: false,
        isKnownDefault: true,
      );
    }
    return (ter: 0.0, isCustom: false, isKnownDefault: false);
  }

  /// Identifies a booked fee using structured evidence. A transfer or a
  /// transaction whose description mentions fees can contain principal.
  static bool isBookedFee({
    required String activity,
    required String category,
    required bool debit,
    required bool transfer,
    required bool splitParent,
  }) {
    if (!debit || transfer || splitParent) return false;
    final label = activity.trim().toLowerCase();
    final name = category.trim().toLowerCase();
    if (const {'fee', 'commission', 'fees'}.contains(label)) return true;
    if (label.isNotEmpty) return false;
    return const {'fees', 'frais', 'bank fees', 'bank fee'}.contains(name) ||
        name.startsWith('frais banc');
  }

  /// Reads paid fees from the same API records on both clients.
  static RealFeesSummary paidFromBook({
    required String currency,
    required List<JsonRow> trades,
    required List<JsonRow> transactions,
  }) {
    final tradeEntries = [
      for (final row in trades)
        if ((row['currency'] ?? row['amount_currency'] ?? currency) == currency)
          (
            accountName: row['account']?['name']?.toString() ?? '—',
            ticker:
                (row['security']?['ticker'] ?? row['name'] ?? '').toString(),
            fee: double.tryParse('${row['fee_decimal'] ?? row['fee']}') ??
                moneyValue(row['fee']) ??
                0.0,
            tradeAmount: moneyValue(row['amount']) ?? 0.0,
          ),
    ];
    final scale = minorScale(currency);
    final feeEntries =
        <({String accountName, String label, double feeAmount})>[];
    for (final row in transactions) {
      if (row['currency'] != currency) continue;
      final activity = (row['investment_activity_label'] ?? '').toString();
      final category = (row['category']?['name'] ?? '').toString();
      final cents = row['signed_amount_cents'];
      if (!isBookedFee(
        activity: activity,
        category: category,
        debit: cents is int ? cents < 0 : row['classification'] == 'expense',
        transfer: row['transfer'] != null ||
            const {
              'funds_movement',
              'investment_contribution',
              'cc_payment',
              'loan_payment'
            }.contains(row['kind']),
        splitParent: row['split_parent'] == true,
      )) {
        continue;
      }
      final amount = cents is int
          ? cents.abs() / scale
          : (moneyValue(row['amount'])?.abs() ?? 0.0);
      if (amount > 0) {
        feeEntries.add((
          accountName: row['account']?['name']?.toString() ?? '—',
          label: activity.isNotEmpty ? activity : category,
          feeAmount: amount,
        ));
      }
    }
    return aggregateRealFees(
        currency: currency, trades: tradeEntries, feeTransactions: feeEntries);
  }

  /// Aggregates actual paid fees from trade records and fee-classified
  /// transactions (investment fee/commission + bank Fees category).
  static RealFeesSummary aggregateRealFees({
    required String currency,
    required List<
            ({
              String accountName,
              String ticker,
              double fee,
              double tradeAmount
            })>
        trades,
    required List<({String accountName, String label, double feeAmount})>
        feeTransactions,
  }) {
    var tradingFees = 0.0;
    var tradedVolume = 0.0;
    var accountFees = 0.0;
    var count = 0;

    final accountTotals = <String, ({double amount, int count})>{};
    final securityTotals = <String, ({double amount, int count})>{};

    void bump(Map<String, ({double amount, int count})> target, String key,
        double amount) {
      if (key.isEmpty || amount <= 0) return;
      final prev = target[key];
      target[key] = (
        amount: (prev?.amount ?? 0) + amount,
        count: (prev?.count ?? 0) + 1,
      );
    }

    for (final t in trades) {
      final vol = t.tradeAmount.abs();
      if (vol.isFinite) tradedVolume += vol;
      final fee = t.fee.abs();
      if (!fee.isFinite || fee <= 0) continue;
      tradingFees += fee;
      count++;
      bump(accountTotals, t.accountName, fee);
      bump(securityTotals, normalizeTicker(t.ticker), fee);
    }

    for (final tx in feeTransactions) {
      final fee = tx.feeAmount.abs();
      if (!fee.isFinite || fee <= 0) continue;
      accountFees += fee;
      count++;
      bump(accountTotals, tx.accountName, fee);
    }

    List<FeeBreakdownEntry> rank(
      Map<String, ({double amount, int count})> map,
    ) =>
        [
          for (final e in map.entries)
            FeeBreakdownEntry(
              label: e.key,
              amount: e.value.amount,
              count: e.value.count,
            ),
        ]..sort((a, b) => b.amount.compareTo(a.amount));

    return RealFeesSummary(
      currency: currency,
      totalFees: tradingFees + accountFees,
      tradingFees: tradingFees,
      accountFees: accountFees,
      tradedVolume: tradedVolume,
      feeEventCount: count,
      byAccount: rank(accountTotals),
      bySecurity: rank(securityTotals),
    );
  }

  /// Computes weighted TER, wrapper fees, and annual euro cost across
  /// the user's current holdings and accounts.
  static OngoingFeesSummary analyzeOngoing({
    required String currency,
    required List<({String ticker, String name, double value})> holdings,
    required List<({String accountId, String accountName, double value})>
        accounts,
    required FeeRateConfig config,
  }) {
    final groupedHoldings = <String, ({String name, double value})>{};
    for (final h in holdings) {
      if (!h.value.isFinite || h.value <= 0) continue;
      final norm = normalizeTicker(h.ticker);
      if (norm.isEmpty) continue;
      final prev = groupedHoldings[norm];
      groupedHoldings[norm] = (
        name: prev?.name ?? h.name,
        value: (prev?.value ?? 0) + h.value,
      );
    }

    final totalHoldingsValue =
        groupedHoldings.values.fold(0.0, (sum, h) => sum + h.value);

    var terCostSum = 0.0;
    final holdingRows = <HoldingOngoingFee>[];
    for (final e in groupedHoldings.entries) {
      final resolved = resolveTer(e.key, config);
      final cost = e.value.value * resolved.ter;
      terCostSum += cost;
      holdingRows.add(HoldingOngoingFee(
        ticker: e.key,
        name: e.value.name,
        value: e.value.value,
        ter: resolved.ter,
        annualCost: cost,
        isCustom: resolved.isCustom,
        isKnownDefault: resolved.isKnownDefault,
      ));
    }
    holdingRows.sort((a, b) {
      final byCost = b.annualCost.compareTo(a.annualCost);
      return byCost != 0 ? byCost : b.value.compareTo(a.value);
    });

    final totalAccountsValue =
        accounts.fold(0.0, (sum, a) => sum + math.max(0.0, a.value));
    var wrapperCostSum = 0.0;
    final accountRows = <AccountWrapperFee>[];
    for (final a in accounts) {
      final val = math.max(0.0, a.value);
      final rate = config.accountWrapperFees[a.accountId] ?? 0.0;
      final cost = val * rate;
      wrapperCostSum += cost;
      accountRows.add(AccountWrapperFee(
        accountId: a.accountId,
        accountName: a.accountName,
        value: val,
        wrapperRate: rate,
        annualCost: cost,
      ));
    }
    accountRows.sort((a, b) {
      final byCost = b.annualCost.compareTo(a.annualCost);
      return byCost != 0 ? byCost : b.value.compareTo(a.value);
    });

    final baseTotal =
        totalAccountsValue > 0 ? totalAccountsValue : totalHoldingsValue;

    return OngoingFeesSummary(
      currency: currency,
      totalInvestedValue: baseTotal,
      weightedTerRate:
          totalHoldingsValue > 0 ? terCostSum / totalHoldingsValue : 0.0,
      weightedWrapperRate:
          totalAccountsValue > 0 ? wrapperCostSum / totalAccountsValue : 0.0,
      totalAnnualCost: terCostSum + wrapperCostSum,
      holdings: holdingRows,
      accounts: accountRows,
    );
  }

  /// Simulates compounded fee drag over [horizonYears] (default 30) comparing
  /// [currentFeeRate] against [targetFeeRate] on [grossAnnualReturn].
  static FeeDragResult simulateFeeDrag({
    required double startingCapital,
    required double monthlyContribution,
    required double grossAnnualReturn,
    required double currentFeeRate,
    required double targetFeeRate,
    int horizonYears = 30,
    double? fireTarget,
    int? startYear,
  }) {
    final baseYear = startYear ?? DateTime.now().year;
    final horizon = horizonYears.clamp(10, 40);
    final capital0 = math.max(0.0, startingCapital);
    final monthlyContrib = math.max(0.0, monthlyContribution);

    double monthlyFromAnnual(double annual) => annual <= -1.0
        ? -1.0
        : math.pow(1.0 + annual, 1.0 / 12.0).toDouble() - 1.0;

    final currentMonthly =
        monthlyFromAnnual(grossAnnualReturn - currentFeeRate);
    final targetMonthly = monthlyFromAnnual(grossAnnualReturn - targetFeeRate);

    var curBal = capital0;
    var tgtBal = capital0;
    final points = <FeeDragPoint>[
      FeeDragPoint(
        yearOffset: 0,
        calendarYear: baseYear,
        currentFeeValue: capital0,
        targetFeeValue: capital0,
      ),
    ];

    for (var y = 1; y <= horizon; y++) {
      for (var m = 0; m < 12; m++) {
        curBal =
            math.max(0.0, curBal * (1.0 + currentMonthly) + monthlyContrib);
        tgtBal = math.max(0.0, tgtBal * (1.0 + targetMonthly) + monthlyContrib);
      }
      points.add(FeeDragPoint(
        yearOffset: y,
        calendarYear: baseYear + y,
        currentFeeValue: curBal,
        targetFeeValue: tgtBal,
      ));
    }

    double lossAt(int year) {
      final clamped = year.clamp(0, points.length - 1);
      return points[clamped].cumulativeLoss;
    }

    int? extraMonths;
    if (fireTarget != null && fireTarget > 0) {
      int? monthsToReach(double mRate) {
        if (capital0 >= fireTarget) return 0;
        var b = capital0;
        for (var m = 1; m <= 60 * 12; m++) {
          b = math.max(0.0, b * (1.0 + mRate) + monthlyContrib);
          if (b >= fireTarget) return m;
        }
        return null;
      }

      final curMonths = monthsToReach(currentMonthly);
      final tgtMonths = monthsToReach(targetMonthly);
      if (curMonths != null && tgtMonths != null) {
        extraMonths = curMonths - tgtMonths;
      }
    }

    return FeeDragResult(
      points: points,
      lossAt10Years: lossAt(10),
      lossAt20Years: lossAt(20),
      lossAt30Years: lossAt(30),
      extraFireMonths: extraMonths,
    );
  }
}
