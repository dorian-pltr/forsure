import 'dart:math' as math;

DateTime dayOf(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day);
String isoDay(DateTime value) => value.toIso8601String().substring(0, 10);

/// Selects the same fully covered, observed, or partial return for the
/// mobile performance chart and the headless report.
({
  PeriodReturn full,
  bool complete,
  List<ReturnPoint> estimate,
  bool useEstimate,
  bool changingScope,
  bool observed,
}) portfolioReturnWindow(
  List<List<ReturnDay>> series,
  DateTime? start,
  DateTime end, {
  required bool investedOnly,
}) {
  final full = combineSeriesUnion(series);
  final complete = full.hasReturn && full.coversPeriod(start, end);
  final incomplete = series.any((days) => days.isEmpty) ||
      !complete || full.twr == null || full.gain == null;
  final first = full.days.firstOrNull?.date;
  final changingScope = series.any((days) =>
      days.isEmpty || (first != null && days.first.date.isAfter(first)));
  final observed = incomplete && (investedOnly || changingScope);
  final estimate = observed
      ? estimateObservedPortfolioCurve(series)
      : full.twr == null ? full.estimateCurve() : <ReturnPoint>[];
  return (
    full: full,
    complete: complete,
    estimate: estimate,
    useEstimate: estimate.length >= (observed ? 1 : 2),
    changingScope: changingScope,
    observed: observed,
  );
}

/// One day in one currency, in its minor unit. Flows enter at the open and
/// leave at the close. A signed internal movement nets across the chosen scope.
class ReturnDay {
  const ReturnDay(this.date, this.open, this.close,
      {this.inflow = 0,
      this.outflow = 0,
      this.internal = 0,
      this.zeroFrom,
      this.verified = true});
  /// Actual zero close supporting a gap in this wallet, never a new statement.
  final DateTime? zeroFrom;
  final DateTime date;
  final int open, close, inflow, outflow, internal;
  final bool verified;
  int get deposits => inflow + math.max(0, internal);
  int get withdrawals => outflow + math.max(0, -internal);
  int get net => deposits - withdrawals;
  int get gain => close - open - net;
  ReturnDay plus(ReturnDay b) => ReturnDay(date, open + b.open, close + b.close,
      inflow: inflow + b.inflow,
      outflow: outflow + b.outflow,
      internal: internal + b.internal,
      verified: verified && b.verified);
}

/// Group reports by the original statement, including after date filtering.
Map<DateTime, List<DateTime>> zeroReports(Iterable<ReturnDay> days) {
  final groups = <DateTime, List<DateTime>>{};
  for (final day in days) {
    if (day.zeroFrom case final source?) {
      (groups[source] ??= []).add(day.date);
    }
  }
  return groups;
}

class ReturnPoint {
  const ReturnPoint(this.day, this.capital, this.rate);
  final ReturnDay day;
  final int? capital;
  final double? rate;
}

class PeriodReturn {
  PeriodReturn(this.days) {
    var factor = 1.0;
    var rateKnown = true;
    var flowsKnown = true;
    var contributed = 0;
    DateTime? last;
    int? previous;
    for (final d in days) {
      final consecutive = last == null || d.date.difference(last).inDays == 1;
      flowsKnown = flowsKnown &&
          d.verified &&
          consecutive &&
          (previous == null || previous == d.open);
      final denominator = d.open + d.deposits;
      if (denominator > 0) {
        factor *= (d.close + d.withdrawals) / denominator;
      } else if (denominator != 0 || d.close + d.withdrawals != 0) {
        rateKnown = false;
      }
      if (denominator > 0) hasCapital = true;
      contributed += d.net;
      points.add(ReturnPoint(
          d,
          flowsKnown ? days.first.open + contributed : null,
          flowsKnown && rateKnown && hasCapital && factor.isFinite
              ? factor - 1
              : null));
      last = d.date;
      previous = d.close;
    }
  }

  final List<ReturnDay> days;
  final points = <ReturnPoint>[];
  bool hasCapital = false;
  late final partialReturn = latestVerifiedRun;
  int? get estimatedGain => partialReturn.gain;
  double? get estimatedTwr => partialReturn.twr;
  bool get hasEstimatedReturn => estimatedGain != null || estimatedTwr != null;
  int? get gain => points.lastOrNull?.capital == null
      ? null
      : days.last.close - points.last.capital!;
  int? get deposits =>
      gain == null ? null : points.last.capital! - days.first.open;
  double? get twr => points.lastOrNull?.rate;

  bool get hasReturn => gain != null || twr != null;
  PeriodReturn get availableReturn => hasReturn ? this : partialReturn;

  bool coversPeriod(DateTime? start, DateTime end) =>
      days.isNotEmpty &&
      (start == null || !days.first.date.isAfter(start)) &&
      !days.last.date.isBefore(end);

  /// Link usable daily returns across breaks in coverage for the estimated
  /// chart. An omitted day has no point and contributes no factor.
  List<ReturnPoint> estimateCurve() {
    final estimate = <ReturnPoint>[];
    var factor = 1.0;
    for (final day in days) {
      final openingCapital = day.open + day.deposits;
      final closingCapital = day.close + day.withdrawals;
      if (!day.verified || openingCapital <= 0 || closingCapital < 0) {
        continue;
      }

      final nextFactor = factor * (closingCapital / openingCapital);
      if (!nextFactor.isFinite) continue;
      factor = nextFactor;
      estimate.add(ReturnPoint(day, null, factor - 1));
    }
    return estimate;
  }

  /// Last uninterrupted run of reconciled days, with its own opening base.
  PeriodReturn get latestVerifiedRun {
    var end = days.length;
    while (end > 0 && !days[end - 1].verified) {
      end--;
    }
    if (end == 0) return PeriodReturn([]);
    var start = end - 1;
    while (start > 0 &&
        days[start - 1].verified &&
        days[start].open == days[start - 1].close &&
        days[start].date.difference(days[start - 1].date).inDays == 1) {
      start--;
    }
    return PeriodReturn(days.sublist(start, end));
  }

  /// XIRR only for conventional cash flows with a unique root and >=1 year.
  double? get annualizedPersonalReturn {
    if (gain == null || days.last.date.difference(days.first.date).inDays < 364)
      return null;
    final start = days.first.date.subtract(const Duration(days: 1));
    final flows = <DateTime, int>{start: -days.first.open};
    for (final d in days) {
      if (d.deposits != 0)
        flows.update(
            d.date.subtract(const Duration(days: 1)), (n) => n - d.deposits,
            ifAbsent: () => -d.deposits);
      if (d.withdrawals != 0)
        flows.update(d.date, (n) => n + d.withdrawals,
            ifAbsent: () => d.withdrawals);
    }
    flows.update(days.last.date, (n) => n + days.last.close,
        ifAbsent: () => days.last.close);
    final dated = flows.entries.where((e) => e.value != 0).toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    if (dated.isEmpty || dated.first.value >= 0 || dated.last.value <= 0)
      return null;
    var positive = false;
    for (final e in dated) {
      if (positive && e.value < 0) return null;
      positive = e.value > 0;
    }
    double npv(double r) => dated.fold(
        0.0,
        (n, e) =>
            n +
            e.value / math.pow(1 + r, e.key.difference(start).inDays / 365));
    var low = -0.9999, high = 1.0;
    while (npv(high) > 0 && high < 1e6) {
      high = high * 2 + 1;
    }
    if (npv(low) <= 0 || npv(high) > 0) return null;
    for (var i = 0; i < 80; i++) {
      final mid = (low + high) / 2;
      if (npv(mid) > 0) {
        low = mid;
      } else {
        high = mid;
      }
    }
    return (low + high) / 2;
  }
}

/// Compare accounts over their common coverage; never insert zero balances
/// for the time before an account's first reliable observation.
PeriodReturn combineSeries(List<List<ReturnDay>> series) {
  if (series.isEmpty || series.any((s) => s.isEmpty)) return PeriodReturn([]);
  final start =
      series.map((s) => s.first.date).reduce((a, b) => a.isAfter(b) ? a : b);
  final end =
      series.map((s) => s.last.date).reduce((a, b) => a.isBefore(b) ? a : b);
  final sums = <DateTime, ReturnDay>{};
  final counts = <DateTime, int>{};
  for (final days in series) {
    for (final d in days) {
      if (d.date.isBefore(start) || d.date.isAfter(end)) continue;
      sums.update(d.date, (a) => a.plus(d), ifAbsent: () => d);
      counts.update(d.date, (n) => n + 1, ifAbsent: () => 1);
    }
  }
  final result = sums.values
      .where((d) => counts[d.date] == series.length)
      .toList()
    ..sort((a, b) => a.date.compareTo(b.date));
  return PeriodReturn(result);
}

/// Combines valuations across observed dates. A verified daily return requires
/// an observation for every selected account.
PeriodReturn combineSeriesUnion(List<List<ReturnDay>> series) =>
    _combineSeriesUnion(series, useObservedAccounts: false);

typedef PortfolioValueCoverage = ({
  DateTime? oldestCarriedClose,
  bool missingAccount,
});

/// Records older closes and accounts without an observation independently.
Map<DateTime, PortfolioValueCoverage> partialPortfolioValueDates(
    Iterable<DateTime> dates, List<List<ReturnDay>> series) {
  final observed = [
    for (final days in series) {for (final day in days) day.date: day},
  ];
  final lastClose = List<ReturnDay?>.filled(series.length, null);
  final partial = <DateTime, PortfolioValueCoverage>{};
  for (final date in dates) {
    var oldest = date;
    var missing = false;
    for (var i = 0; i < observed.length; i++) {
      if (observed[i][date] case final day?) lastClose[i] = day;
      final close = lastClose[i];
      if (close == null) {
        missing = true;
      } else if (close.date.isBefore(date)) {
        if (close.close == 0) {
          missing = true;
        } else if (close.date.isBefore(oldest)) {
          oldest = close.date;
        }
      }
    }
    if (missing || oldest != date) {
      partial[date] = (
        oldestCarriedClose: oldest == date ? null : oldest,
        missingAccount: missing,
      );
    }
  }
  return partial;
}

/// Estimates return using the accounts that have begun reporting. Once an
/// account joins the curve, a missing or unreconciled mark still leaves a gap.
List<ReturnPoint> estimateObservedPortfolioCurve(List<List<ReturnDay>> series) =>
    _combineSeriesUnion(series, useObservedAccounts: true).estimateCurve();

PeriodReturn _combineSeriesUnion(List<List<ReturnDay>> series,
    {required bool useObservedAccounts}) {
  final nonEmpty = series.where((s) => s.isNotEmpty).toList();
  if (nonEmpty.isEmpty) return PeriodReturn([]);
  if (series.length == 1) return PeriodReturn(nonEmpty.first);

  final allDates = <DateTime>{};
  final byWallet = <Map<DateTime, ReturnDay>>[];
  for (final days in nonEmpty) {
    final map = <DateTime, ReturnDay>{};
    for (final d in days) {
      map[d.date] = d;
      allDates.add(d.date);
    }
    byWallet.add(map);
  }
  final dates = allDates.toList()..sort();
  final earliest = dates.first;

  final lastClose = List<int?>.filled(nonEmpty.length, null);
  final started = List<bool>.filled(nonEmpty.length, false);
  final combined = <ReturnDay>[];

  for (final date in dates) {
    var open = 0;
    var close = 0;
    var inflow = 0;
    var outflow = 0;
    var internal = 0;
    var verified = useObservedAccounts || nonEmpty.length == series.length;

    for (var i = 0; i < nonEmpty.length; i++) {
      final d = byWallet[i][date];
      if (d != null) {
        if (!started[i]) {
          started[i] = true;
          if (date.isAfter(earliest) && d.open > 0) {
            // Wallet joined mid-period with an existing balance: treat its
            // initial balance as capital entering at open, not market gain.
            close += d.close;
            inflow += d.open + d.inflow;
            outflow += d.outflow;
            internal += d.internal;
            verified = verified && d.verified;
          } else {
            open += d.open;
            close += d.close;
            inflow += d.inflow;
            outflow += d.outflow;
            internal += d.internal;
            verified = verified && d.verified;
          }
        } else {
          open += d.open;
          close += d.close;
          inflow += d.inflow;
          outflow += d.outflow;
          internal += d.internal;
          verified = verified && d.verified;
        }
        lastClose[i] = d.close;
      } else if (started[i] && lastClose[i] != null) {
        // Preserve the last known value without asserting why a mark is missing.
        verified = false;
        final carry = lastClose[i]!;
        open += carry;
        close += carry;
      } else if (!useObservedAccounts) {
        // The account may have existed before its first available observation.
        verified = false;
      }
    }

    combined.add(ReturnDay(
      date,
      open,
      close,
      inflow: inflow,
      outflow: outflow,
      internal: internal,
      verified: verified,
    ));
  }

  return PeriodReturn(combined);
}
