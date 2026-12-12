import 'dart:math' as math;
import 'dart:convert';
import 'package:intl/intl.dart';

import '../models/account_holding.dart';
import '../models/portfolio_history.dart';
import '../utils/amount_parser.dart';
import '../models/investment_account.dart';

typedef JsonRow = Map<String, dynamic>;

abstract interface class PortfolioDataReader {
  Future<List<JsonRow>> list(String path, Map<String, String> filters);
}

double? moneyValue(Object? raw) {
  if (raw == null) return null;
  try {
    final value = AmountParser.parse('$raw', locale: 'en').value;
    return value.isFinite ? value : null;
  } on FormatException {
    return null;
  }
}

int minorScale(String c) => math
    .pow(10, NumberFormat.simpleCurrency(name: c).decimalDigits ?? 2)
    .toInt();
String holdingKey(String account, AccountHolding h) =>
    h.securityId ?? '$account/${h.ticker ?? h.id}';
typedef PositionKey = ({String security, String currency});
typedef WalletKey = ({String account, String currency});
typedef HoldingLot = ({InvestmentAccount wallet, AccountHolding holding});

class PositionGroup {
  PositionGroup(this.name, this.currency);
  final String name, currency;
  final lots = <HoldingLot>[];
  double? get value => sumComplete(lots.map((p) =>
      double.tryParse(p.holding.amountDecimal ?? '') ??
      moneyValue(p.holding.amount)));
  double? get quantity =>
      sumComplete(lots.map((p) => double.tryParse(p.holding.quantity)));
  double? get cost => sumComplete(lots.map((p) {
        final q = double.tryParse(p.holding.quantity),
            c = p.holding.averageCost == null
                ? null
                : double.tryParse(p.holding.averageCostDecimal ?? '') ??
                    moneyValue(p.holding.averageCost);
        return q == null || c == null ? null : q * c;
      }));
  static double? sumComplete(Iterable<double?> numbers) {
    var sum = 0.0;
    for (final n in numbers) {
      if (n == null || !n.isFinite) return null;
      sum += n;
    }
    return sum;
  }
}

Map<PositionKey, PositionGroup> groupPositions(
        List<InvestmentAccount> wallets) =>
    groupHoldingLots([
      for (final wallet in wallets)
        for (final holding in wallet.positions ?? <AccountHolding>[])
          (wallet: wallet, holding: holding),
    ]);

Map<PositionKey, PositionGroup> groupHoldingLots(Iterable<HoldingLot> lots) {
  final groups = <PositionKey, PositionGroup>{};
  for (final lot in lots) {
    final h = lot.holding;
    final key = (
      security: holdingKey(lot.wallet.account.id, h),
      currency: h.currency,
    );
    groups
        .putIfAbsent(
            key,
            () => PositionGroup(h.securityName ?? h.ticker ?? '—', h.currency))
        .lots
        .add(lot);
  }
  return groups;
}

class QuoteWindow {
  const QuoteWindow(
      this.start, this.end, this.firstPrice, this.lastPrice, this.account);
  final DateTime start, end;
  final double firstPrice, lastPrice;
  final String account;
  double get change => lastPrice / firstPrice - 1;
}

class PortfolioReport {
  final wallets = <WalletKey, List<ReturnDay>>{};
  final cryptoInvested = <WalletKey, List<ReturnDay>>{};
  final quotes = <(String, PositionKey), QuoteWindow>{};
  final securities = <PositionKey, List<List<ReturnDay>>>{};
  final positionWallets = <(String, PositionKey), List<ReturnDay>>{};
  final trades = <PositionKey, List<JsonRow>>{};
  final missingCurrencies = <String>{};

  static String _listKey(String path, Map<String, String> filters) =>
      jsonEncode([path, filters]);

  static Future<PortfolioReport> load(PortfolioDataReader api,
      List<InvestmentAccount> accounts, DateTime? start, DateTime end,
      {Map<String, Object?>? snapshot}) {
    return _build(accounts, start, end, (path, filters) async {
      final rows = await api.list(path, filters);
      snapshot?[_listKey(path, filters)] = rows;
      return rows;
    });
  }

  static Future<PortfolioReport> fromSnapshot(
      List<InvestmentAccount> accounts, DateTime? start, DateTime end,
      Map<String, dynamic> snapshot) {
    return _build(accounts, start, end, (path, filters) async {
      final rows = snapshot[_listKey(path, filters)] as List;
      return rows.cast<JsonRow>().toList();
    });
  }

  /// Reuses a window already downloaded for the same set of portfolios. The
  /// calculations run on the intersection, including the opening holding day.
  static Future<PortfolioReport> fromCachedWindow(
      List<InvestmentAccount> accounts,
      DateTime? start,
      DateTime end,
      DateTime? cachedStart,
      DateTime cachedEnd,
      Map<String, dynamic> snapshot) {
    return _build(accounts, start, end, (path, filters) async {
      final source = {
        if (filters['portfolio_view'] case final view?) 'portfolio_view': view,
        if (filters['account_id'] case final account?) 'account_id': account,
        if (filters['status'] case final status?) 'status': status,
        if (cachedStart != null)
          'start_date': isoDay(path == 'holdings'
              ? cachedStart.subtract(const Duration(days: 1))
              : cachedStart),
        'end_date': isoDay(cachedEnd),
      };
      final rows = (snapshot[_listKey(path, source)] as List).cast<JsonRow>();
      if (path == 'transfers') return rows.toList();
      final first = filters['start_date'];
      final last = filters['end_date']!;
      return rows.where((row) {
        final date = row['date'];
        return date is String &&
            (first == null || date.compareTo(first) >= 0) &&
            date.compareTo(last) <= 0;
      }).toList();
    }, coverageStart: cachedStart);
  }

  static Future<PortfolioReport> _build(
      List<InvestmentAccount> accounts,
      DateTime? start,
      DateTime end,
      Future<List<JsonRow>> Function(String, Map<String, String>) list,
      {DateTime? coverageStart}) async {
    final report = PortfolioReport();
    final selected = accounts.map((w) => w.account.id).toSet();
    final emptyOpenings = <WalletKey>{};
    Set<String>? confirmedTransfers;
    for (final w in accounts) {
      final filters = {
        'account_id': w.account.id,
        if (start != null) 'start_date': isoDay(start),
        'end_date': isoDay(end)
      };
      final values = await Future.wait([
        list('balances', filters),
        list('transactions', filters),
        list('trades', filters),
        list('holdings', {
          'portfolio_view': 'history',
          ...filters,
          if (start != null)
            'start_date': isoDay(start.subtract(const Duration(days: 1)))
        }),
      ]);
      final balances = values[0]
        ..sort((a, b) => a['date'].compareTo(b['date']) as int);
      final transactions = values[1], trades = values[2], holdings = values[3];
      if (transactions.any((row) => row['transfer'] != null)) {
        confirmedTransfers ??= (await list('transfers', {
          'status': 'confirmed',
          if (start != null) 'start_date': isoDay(start),
          'end_date': isoDay(end)
        }))
            .where((r) => r['status'] == 'confirmed')
            .map((r) => r['id'])
            .whereType<String>()
            .toSet();
      }
      final currency = w.account.currency;
      if (w.account.accountType == 'crypto') {
        report._readQuotes(w.account.id, holdings);
      }
      if (balances.isEmpty || balances.any((r) => r['currency'] != currency)) {
        report.missingCurrencies.add(currency);
        for (final h in w.positions ?? <AccountHolding>[]) {
          final key =
              (security: holdingKey(w.account.id, h), currency: h.currency);
          (report.securities[key] ??= []).add([]);
        }
        continue;
      }
      final txByDay =
          _byDay(transactions.where((r) => r['split_parent'] != true));
      final tradeByDay = _byDay(trades);
      final walletDays = <ReturnDay>[];
      for (final row in balances) {
        if (row['start_balance_cents'] is! int ||
            row['end_balance_cents'] is! int) {
          continue;
        }
        final date = row['date'] as String;
        walletDays.add(walletDay(row, txByDay[date] ?? [],
            tradeByDay[date] ?? [], selected, confirmedTransfers ?? {}));
      }
      report.wallets[(account: w.account.id, currency: currency)] = walletDays;
      report._addSecurities(
          w.account.id, holdings, trades, transactions, walletDays,
          spot: w.account.accountType == 'crypto');
      report._readInvested(w.account.id, currency, balances, trades,
          spot: w.account.accountType == 'crypto');
      final walletKey = (account: w.account.id, currency: currency);
      final firstDate = balances.first['date'] as String;
      final opening = walletDays.firstOrNull;
      final positionOpening = report.cryptoInvested[walletKey]?.firstOrNull;
      if (opening != null &&
          positionOpening != null &&
          isoDay(opening.date) == firstDate &&
          positionOpening.date == opening.date &&
          opening.verified &&
          positionOpening.verified &&
          opening.open == 0 &&
          positionOpening.open == 0 &&
          balances.first['start_cash_balance_cents'] == 0 &&
          ![...transactions, ...trades].any((r) =>
              r['date'] is! String ||
              (r['date'] as String).compareTo(firstDate) < 0) &&
          _emptyBefore(holdings, firstDate, currency,
              w.account.accountType == 'crypto')) {
        emptyOpenings.add(walletKey);
      }
    }
    report._extendEmptyOpenings(emptyOpenings, start, coverageStart);
    return report;
  }

  static bool _emptyBefore(
      List<JsonRow> holdings, String firstDate, String currency, bool spot) {
    final scale = minorScale(currency);
    for (final row in holdings) {
      final date = row['date'];
      if (date is! String) return false;
      if (date.compareTo(firstDate) >= 0) continue;
      final qty = double.tryParse('${row['qty']}');
      final value = moneyValue(row['amount']);
      if (row['currency'] != currency ||
          qty == null ||
          !qty.isFinite ||
          value == null) {
        return false;
      }
      if (qty == 0 && value == 0) continue;
      final price = moneyValue(row['price']);
      if (!spot ||
          qty.abs() > 2e-8 ||
          value.abs() * scale >= .5 ||
          price == null ||
          price <= 0 ||
          qty.abs() * price * scale >= .5) {
        return false;
      }
    }
    return true;
  }

  void _extendEmptyOpenings(
      Set<WalletKey> emptyOpenings, DateTime? start, DateTime? coverageStart) {
    DateTime? first = start == null ? null : dayOf(start);
    if (first == null) {
      for (final days in wallets.values) {
        final date = days.firstOrNull?.date;
        if (date != null && (first == null || date.isBefore(first))) {
          first = date;
        }
      }
    }
    if (first == null) return;
    if (coverageStart != null && first.isBefore(dayOf(coverageStart))) {
      first = dayOf(coverageStart);
    }
    final from = first;
    // A reconciled zero opening in both books plus the absence of earlier
    // movements establishes the contribution boundary of this portfolio.
    // Leave missing and nonzero openings, and every internal gap, untouched.
    void extend(List<ReturnDay>? days) {
      if (days == null || days.isEmpty) return;
      final count = days.first.date.difference(from).inDays;
      if (count <= 0) return;
      days.insertAll(0, [
        for (var i = 0; i < count; i++)
          ReturnDay(from.add(Duration(days: i)), 0, 0)
      ]);
    }

    for (final key in emptyOpenings) {
      extend(wallets[key]);
      extend(cryptoInvested[key]);
      for (final entry in positionWallets.entries) {
        if (entry.key.$1 == key.account &&
            entry.key.$2.currency == key.currency &&
            entry.value.firstOrNull?.open == 0 &&
            entry.value.firstOrNull?.verified == true) {
          extend(entry.value);
        }
      }
    }
  }

  // Compare two marks from the same source, instrument and currency. Preserve
  // both dates because an exchange may have joined mid-period.
  void _readQuotes(String account, List<JsonRow> holdings) {
    for (final row in holdings) {
      final holding = AccountHolding.fromJson(row);
      final price = double.tryParse(holding.price);
      if (price == null || !price.isFinite || price <= 0) continue;
      final key = (
        account,
        (currency: holding.currency, security: holdingKey(account, holding))
      );
      final day = dayOf(holding.date), old = quotes[key];
      if (old == null) {
        quotes[key] = QuoteWindow(day, day, price, price, account);
      } else if (day.isBefore(old.start)) {
        quotes[key] = QuoteWindow(day, old.end, price, old.lastPrice, account);
      } else if (day.isAfter(old.end)) {
        quotes[key] =
            QuoteWindow(old.start, day, old.firstPrice, price, account);
      }
    }
  }

  QuoteWindow? quoteFor(PositionKey key, PositionGroup group) {
    final candidates = group.lots
        .map((lot) => quotes[(lot.wallet.account.id, key)])
        .whereType<QuoteWindow>()
        .where((q) => q.end.isAfter(q.start))
        .toList()
      ..sort((a, b) {
        final length =
            b.end.difference(b.start).compareTo(a.end.difference(a.start));
        if (length != 0) return length;
        final recent = b.end.compareTo(a.end);
        return recent != 0 ? recent : a.account.compareTo(b.account);
      });
    return candidates.firstOrNull;
  }

  void _readInvested(String account, String currency, List<JsonRow> balances,
      List<JsonRow> trades,
      {required bool spot}) {
    final unmatched = <String>{};
    for (final trade in trades) {
      final key = (
        security: trade['security']?['id']?.toString() ?? '',
        currency: currency
      );
      if (trade['amount_currency'] != currency ||
          trade['currency'] != currency ||
          !positionWallets.containsKey((account, key))) {
        unmatched.add(trade['date'] as String);
      }
    }
    final totals = <DateTime, ReturnDay>{};
    final count = <DateTime, int>{};
    for (final entry in positionWallets.entries) {
      if (entry.key.$1 != account || entry.key.$2.currency != currency)
        continue;
      for (final day in entry.value) {
        totals.update(day.date, (v) => v.plus(day), ifAbsent: () => day);
        count.update(day.date, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    final days = <ReturnDay>[];
    for (final b in balances) {
      final open = b['start_non_cash_balance_cents'],
          close = b['end_non_cash_balance_cents'];
      if (open is! int || close is! int) continue;
      final date = dayOf(DateTime.parse(b['date']));
      final assets = totals[date];
      // Each position is rounded separately, while the balance rounds the sum.
      final tolerance = ((count[date] ?? 0) / 2).ceil();
      final previous = days.lastOrNull;
      var opening = open;
      if (!spot &&
          previous != null &&
          previous.verified &&
          date.difference(previous.date).inDays == 1 &&
          open == close &&
          open != previous.close &&
          b['net_market_flows_cents'] == 0 &&
          assets != null &&
          assets.verified &&
          assets.inflow == 0 &&
          assets.outflow == 0 &&
          (assets.open - previous.close).abs() <= tolerance &&
          (assets.close - close).abs() <= tolerance) {
        // A broker can seed a fresh statement day with the closing position
        // on both sides. Use the prior close only when both holdings agree.
        opening = previous.close;
      }
      final verified = !unmatched.contains(isoDay(date)) &&
          assets != null &&
          assets.verified &&
          (assets.open - opening).abs() <= tolerance &&
          (assets.close - close).abs() <= tolerance;
      days.add(ReturnDay(date, opening, close,
          inflow: assets?.inflow ?? 0,
          outflow: assets?.outflow ?? 0,
          verified: verified));
    }
    cryptoInvested[(account: account, currency: currency)] = days;
  }

  static Map<String, List<JsonRow>> _byDay(Iterable<JsonRow> rows) {
    final map = <String, List<JsonRow>>{};
    for (final row in rows) {
      (map[row['date']] ??= []).add(row);
    }
    return map;
  }

  static ReturnDay walletDay(JsonRow row, List<JsonRow> transactions,
      List<JsonRow> trades, Set<String> selected,
      [Set<String> confirmedTransfers = const {}]) {
    final currency = row['currency'] as String;
    final scale = minorScale(currency);
    final open = row['start_balance_cents'] as int?,
        close = row['end_balance_cents'] as int?,
        market = row['net_market_flows_cents'] as int?;
    var verified = open != null && close != null && market != null;
    var incoming = 0, outgoing = 0, internal = 0, earnings = 0;
    for (final tx in transactions) {
      final amount = tx['signed_amount_cents'] as int?;
      final label =
          (tx['investment_activity_label'] ?? '').toString().toLowerCase();
      if (amount == null || tx['currency'] != currency) {
        verified = false;
        continue;
      }
      if (tx['transfer'] != null &&
          !confirmedTransfers.contains(tx['transfer']['id'])) {
        verified = false;
        continue;
      }
      if ({
        'interest',
        'dividend',
        'fee',
        'tax',
        'withholding tax',
        'commission',
        'funding'
      }.contains(label)) {
        earnings += amount;
      } else if (tx['transfer'] != null ||
          {'deposit', 'withdrawal', 'contribution', 'distribution'}
              .contains(label) ||
          tx['kind'] == 'investment_contribution') {
        if (selected.contains(tx['transfer']?['other_account']?['id'])) {
          internal += amount;
        } else if (amount > 0) {
          incoming += amount;
        } else {
          outgoing -= amount;
        }
      } else if (amount != 0) {
        verified = false;
      }
    }
    for (final t in trades) {
      if (double.tryParse('${t['qty']}') != 0) continue;
      final amount = moneyValue(t['amount']);
      if (amount == null || t['amount_currency'] != currency) {
        verified = false;
        continue;
      }
      earnings -= (amount * scale).round();
    }
    if (verified &&
        ((close! - open!) -
                    (incoming - outgoing + internal + market! + earnings))
                .abs() >
            1) verified = false;
    return ReturnDay(dayOf(DateTime.parse(row['date'])), open ?? 0, close ?? 0,
        inflow: incoming,
        outflow: outgoing,
        internal: internal,
        verified: verified);
  }

  void _addSecurities(
      String account,
      List<JsonRow> holdings,
      List<JsonRow> operations,
      List<JsonRow> transactions,
      List<ReturnDay> balances,
      {required bool spot}) {
    final snapshots = <PositionKey, Map<String, AccountHolding>>{};
    final movements = <PositionKey, List<JsonRow>>{};
    for (final row in holdings) {
      final h = AccountHolding.fromJson(row);
      final key = (security: holdingKey(account, h), currency: h.currency);
      (snapshots[key] ??= {})[isoDay(h.date)] = h;
    }
    for (final trade in operations) {
      final id = trade['security']?['id']?.toString();
      if (id == null) continue;
      final key = (security: id, currency: trade['currency'] as String);
      (movements[key] ??= []).add(trade);
      (trades[key] ??= []).add(trade);
    }
    for (final entry in snapshots.entries) {
      final key = entry.key,
          snapshotsByDate = entry.value,
          scale = minorScale(key.currency);
      final byDay = _byDay(movements[key] ?? []);
      final income = _byDay(transactions.where((t) =>
          t['security_id'] == key.security && t['split_parent'] != true));
      final days = <ReturnDay>[];
      for (final day in balances) {
        final date = isoDay(day.date),
            prior = isoDay(day.date.subtract(const Duration(days: 1)));
        final before = snapshotsByDate[prior], after = snapshotsByDate[date];
        final q0 = double.tryParse(before?.quantity ?? '0'),
            q1 = double.tryParse(after?.quantity ?? '0');
        final v0 = moneyValue(before?.amount ?? 0),
            v1 = moneyValue(after?.amount ?? 0);
        var known = q0 != null &&
            q0.isFinite &&
            q1 != null &&
            q1.isFinite &&
            v0 != null &&
            v1 != null;

        // Historical spot snapshots and fills can have different quantity
        // precision. Accept up to two units at eight decimal places only if
        // both quotes put the residual below half a currency minor unit.
        bool roundsAway(double quantity) {
          if (!spot || before == null || after == null || quantity.abs() > 2e-8) {
            return false;
          }
          final p0 = moneyValue(before.price), p1 = moneyValue(after.price);
          return p0 != null &&
              p0 > 0 &&
              p1 != null &&
              p1 > 0 &&
              quantity.abs() * math.max(p0, p1) * scale < .5;
        }

        if (spot &&
            q0 != null &&
            q0 < 0 &&
            !(v0 != null && (v0 * scale).round() == 0 && roundsAway(q0))) {
          known = false;
        }
        if (spot &&
            q1 != null &&
            q1 < 0 &&
            !(v1 != null && (v1 * scale).round() == 0 && roundsAway(q1))) {
          known = false;
        }
        var bought = 0, sold = 0, revenue = 0;
        var delta = 0.0;
        for (final trade in byDay[date] ?? <JsonRow>[]) {
          final q = double.tryParse('${trade['qty']}'),
              amount = moneyValue(trade['amount']);
          if (q == null ||
              !q.isFinite ||
              amount == null ||
              trade['amount_currency'] != key.currency) {
            known = false;
            continue;
          }
          delta += q;
          final cents = (amount * scale).round();
          if (q == 0) {
            revenue -= cents;
          } else if (cents >= 0) {
            bought += cents;
          } else {
            sold -= cents;
          }
        }
        for (final t in income[date] ?? <JsonRow>[]) {
          final amount = t['signed_amount_cents'];
          if (amount is int && t['currency'] == key.currency) {
            revenue += amount;
          } else {
            known = false;
          }
        }
        if (q0 != null && q1 != null) {
          final residual = q1 - q0 - delta;
          if (residual.abs() > 1e-10 && !roundsAway(residual)) {
            known = false;
          }
        }
        // Treat income as a distribution to the security holder. Its value
        // belongs in the gain while recent trades remain gross capital flows.
        days.add(ReturnDay(
            day.date, ((v0 ?? 0) * scale).round(), ((v1 ?? 0) * scale).round(),
            inflow: bought + math.max(-revenue, 0),
            outflow: sold + math.max(revenue, 0),
            verified: known));
      }
      positionWallets[(account, key)] = days;
      (securities[key] ??= []).add(days);
    }
  }

  PeriodReturn byCurrency(String c) => missingCurrencies.contains(c)
      ? PeriodReturn([])
      : combineSeries([
          for (final e in wallets.entries)
            if (e.key.currency == c) e.value,
        ]);
}
