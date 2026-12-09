import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/account.dart';
import 'portfolio_report.dart';
import 'portfolio_reader.dart';
import '../models/account_holding.dart';
import '../utils/amount_parser.dart';
import 'account_detail_service.dart';
import 'accounts_service.dart';
import 'cache_repository.dart';
import 'security_market_service.dart';
import '../models/portfolio_history.dart';

class InvestmentLoadException implements Exception {
  const InvestmentLoadException({this.unauthorized = false});

  final bool unauthorized;
}

class InvestmentAccount {
  const InvestmentAccount(this.account, this.positions);

  final Account account;
  // Null records an unavailable snapshot. An empty list is a valid snapshot.
  final List<AccountHolding>? positions;
}

class InvestmentWeight {
  const InvestmentWeight(this.ticker, this.name, this.currency, this.percent);

  final String ticker;
  final String? name;
  final String currency;
  final double percent;
}

typedef _PositionValue = ({String ticker, String? name, double value});

class InvestmentsService {
  InvestmentsService({http.Client? client, CacheRepository? cache})
      : _client = client ?? http.Client(),
        _ownsClient = client == null,
        _cache = cache ?? CacheRepository.instance;

  final http.Client _client;
  final bool _ownsClient;
  final CacheRepository _cache;
  late final _accounts = AccountsService(client: _client);
  late final _details = AccountDetailService(client: _client);
  late final securityMarket = SecurityMarketService(_client, _cache);

  void close() {
    if (_ownsClient) _client.close();
  }

  Future<List<InvestmentAccount>> positions(String token) async {
    final generation = _cache.generation;
    bool cancelled() => generation != _cache.generation;
    final result = await _accounts.getAllAccounts(
        accessToken: token, cancelled: cancelled);
    if (cancelled()) throw StateError('Superseded');
    _requireSuccess(result);

    final accounts = (result['accounts'] as List<Account>).where((account) {
      return (account.accountType == 'investment' ||
              account.accountType == 'crypto') &&
          !account.excludeFromReports &&
          (account.status == null ||
              account.status == 'active' ||
              account.status == 'draft');
    });

    return Future.wait(accounts.map((account) async {
      final result = await _details.getHoldings(
        accessToken: token,
        accountId: account.id,
        perPage: null,
      );
      if (result['error'] == 'unauthorized') _requireSuccess(result);
      final holdings = (result['holdings'] as List<AccountHolding>?)
          ?.where((holding) => double.tryParse(holding.quantity) != 0)
          .toList();
      return InvestmentAccount(account, holdings);
    }));
  }

  static List<InvestmentWeight> weights(List<InvestmentAccount> accounts) {
    final positions = <String, Map<String, _PositionValue>>{};
    final incomplete = <String>{};

    for (final account in accounts) {
      if (account.positions == null) {
        incomplete.add(account.account.currency);
        continue;
      }

      for (final holding in account.positions!) {
        final ticker = holding.ticker
            ?.trim()
            .toUpperCase()
            .replaceFirst(RegExp(r'^CRYPTO:'), '');
        if (ticker == null || ticker.isEmpty) {
          incomplete.add(holding.currency);
          continue;
        }
        try {
          final amount = AmountParser.parse(holding.amount, locale: 'en').value;
          if (!amount.isFinite || amount < 0) {
            incomplete.add(holding.currency);
            continue;
          }
          final values = positions.putIfAbsent(holding.currency, () => {});
          values.update(
            holding.securityId ?? ticker,
            (position) => (
              ticker: ticker,
              name: position.name ?? holding.securityName,
              value: position.value + amount,
            ),
            ifAbsent: () =>
                (ticker: ticker, name: holding.securityName, value: amount),
          );
        } on FormatException {
          incomplete.add(holding.currency);
        }
      }
    }

    return [
      for (final entry in positions.entries)
        if (!incomplete.contains(entry.key))
          ..._currencyWeights(entry.key, entry.value),
    ];
  }

  static List<InvestmentWeight> _currencyWeights(
    String currency,
    Map<String, _PositionValue> values,
  ) {
    final total =
        values.values.fold<double>(0, (sum, position) => sum + position.value);
    if (total <= 0) return [];
    return values.values
        .map((position) => InvestmentWeight(position.ticker, position.name,
            currency, position.value / total * 100))
        .toList()
      ..sort((a, b) => b.percent.compareTo(a.percent));
  }

  static String reportScope(List<InvestmentAccount> wallets) {
    final accounts = wallets.map((wallet) {
      final account = wallet.account;
      return jsonEncode([account.id, account.currency, account.accountType]);
    }).toList()
      ..sort();
    return jsonEncode(accounts);
  }

  String _reportKey(
          List<InvestmentAccount> wallets, DateTime? start, DateTime end) =>
      'investments:report:v1:${jsonEncode([
            if (start != null) isoDay(start) else null,
            isoDay(end),
            reportScope(wallets),
          ])}';

  Future<({PortfolioReport report, CacheSnapshot snapshot})?> readCachedReport(
      List<InvestmentAccount> wallets, DateTime? start, DateTime end) async {
    final generation = _cache.generation;
    final snapshot =
        await _cache.read(_reportKey(wallets, start, end), allowExpired: true);
    if (snapshot == null || snapshot.payload is! Map) return null;
    try {
      final report = await PortfolioReport.fromSnapshot(wallets, start, end,
          Map<String, dynamic>.from(snapshot.payload as Map));
      if (generation != _cache.generation) return null;
      return (report: report, snapshot: snapshot);
    } catch (_) {
      return null;
    }
  }

  String _latestWindowKey(List<InvestmentAccount> wallets) =>
      'investments:report:latest:${reportScope(wallets)}';

  Future<({PortfolioReport report, CacheSnapshot snapshot})?> readCachedOverlap(
      List<InvestmentAccount> wallets, DateTime? start, DateTime end) async {
    final generation = _cache.generation;
    final pointer =
        await _cache.read(_latestWindowKey(wallets), allowExpired: true);
    if (generation != _cache.generation || pointer?.payload is! List)
      return null;
    try {
      final dates = pointer!.payload as List;
      final savedStart =
          dates[0] == null ? null : dayOf(DateTime.parse(dates[0] as String));
      final savedEnd = dayOf(DateTime.parse(dates[1] as String));
      final first =
          savedStart != null && (start == null || start.isBefore(savedStart))
              ? savedStart
              : start;
      final last = end.isBefore(savedEnd) ? end : savedEnd;
      if (first != null && first.isAfter(last)) return null;
      final snapshot = await _cache
          .read(_reportKey(wallets, savedStart, savedEnd), allowExpired: true);
      if (generation != _cache.generation || snapshot?.payload is! Map)
        return null;
      final report = await PortfolioReport.fromCachedWindow(
          wallets,
          first,
          last,
          savedStart,
          savedEnd,
          Map<String, dynamic>.from(snapshot!.payload as Map));
      if (generation != _cache.generation ||
          report.wallets.values.every((days) => days.isEmpty)) {
        return null;
      }
      return (report: report, snapshot: snapshot);
    } catch (_) {
      return null;
    }
  }

  Future<PortfolioReport> report(List<InvestmentAccount> wallets, String token,
      DateTime? start, DateTime end,
      {bool Function()? cancelled}) async {
    final generation = _cache.generation;
    bool superseded() =>
        generation != _cache.generation || cancelled?.call() == true;
    final snapshot = <String, Object?>{};
    final report = await PortfolioReport.load(
        PortfolioReader(_client, token, cancelled: superseded),
        wallets,
        start,
        end,
        snapshot: snapshot);
    if (!superseded()) {
      await _cache.write(_reportKey(wallets, start, end), snapshot,
          ttl: CacheTtls.investmentsReport,
          tags: const [
            CacheTags.investments,
            CacheTags.accounts,
            CacheTags.transactions
          ]);
      if (!superseded()) {
        await _cache.write(_latestWindowKey(wallets),
            [if (start != null) isoDay(start) else null, isoDay(end)],
            ttl: CacheTtls.investmentsReport,
            tags: const [
              CacheTags.investments,
              CacheTags.accounts,
              CacheTags.transactions
            ]);
      }
    }
    return report;
  }

  void _requireSuccess(Map<String, dynamic> response) {
    if (response['success'] != true) {
      throw InvestmentLoadException(
          unauthorized: response['error'] == 'unauthorized');
    }
  }
}
