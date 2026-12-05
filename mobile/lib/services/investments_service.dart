import 'package:http/http.dart' as http;

import '../models/account.dart';
import '../models/account_balance.dart';
import '../models/account_holding.dart';
import '../utils/amount_parser.dart';
import 'account_detail_service.dart';
import 'accounts_service.dart';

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

class InvestmentReturn {
  const InvestmentReturn(this.currency, this.marketChange, this.openingValue);

  final String currency;
  final int marketChange;
  final int openingValue;

  double? get percent =>
      openingValue > 0 ? marketChange / openingValue * 100 : null;
}

typedef _PositionValue = ({String ticker, String? name, double value});

class InvestmentsService {
  InvestmentsService({http.Client? client})
      : _client = client ?? http.Client(),
        _ownsClient = client == null;

  final http.Client _client;
  final bool _ownsClient;
  late final _accounts = AccountsService(client: _client);
  late final _details = AccountDetailService(client: _client);

  void close() {
    if (_ownsClient) _client.close();
  }

  Future<List<InvestmentAccount>> positions(String token) async {
    final result = await _accounts.getAllAccounts(accessToken: token);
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

  Future<List<InvestmentReturn>> performance({
    required List<InvestmentAccount> accounts,
    required String token,
    required DateTime start,
    required DateTime end,
  }) async {
    String apiDate(DateTime date) => date.toIso8601String().split('T').first;
    final from = apiDate(start);
    final to = apiDate(end);
    final preceding = apiDate(DateTime(start.year, start.month, start.day - 1));
    final series = await Future.wait(accounts.map((account) async {
      final id = account.account.id;
      final results = await Future.wait([
        _details.getBalances(
            accessToken: token, accountId: id, perPage: 1, endDate: preceding),
        _details.getBalances(
            accessToken: token,
            accountId: id,
            perPage: 100,
            startDate: from,
            endDate: to),
      ]);

      for (final result in results) {
        _requireSuccess(result);
      }

      final opening =
          (results.first['balances'] as List<AccountBalance>).firstOrNull;
      final history = [...results.last['balances'] as List<AccountBalance>];
      final totalPages = results.last['total_pages'] as int;
      if (totalPages > 10) throw const InvestmentLoadException();
      for (var page = 2; page <= totalPages; page++) {
        final result = await _details.getBalances(
          accessToken: token,
          accountId: id,
          perPage: 100,
          page: page,
          startDate: from,
          endDate: to,
        );
        _requireSuccess(result);
        history.addAll(result['balances'] as List<AccountBalance>);
      }
      return (opening, history);
    }));

    final openings = <String, int>{};
    final marketChanges = <String, int>{};
    final incomplete = <String>{};
    for (final (opening, history) in series) {
      // A balance series crossing currencies cannot provide a comparable
      // percentage without the historical FX conversion used by Sure.
      final currencies = {
        if (opening != null) opening.currency,
        for (final balance in history) balance.currency,
      };
      if (currencies.length != 1) {
        incomplete.addAll(currencies);
        continue;
      }

      final currency = currencies.single;
      final startValue = opening?.endBalanceCents;
      if ((opening != null && startValue == null) ||
          history.any((balance) => balance.netMarketFlowsCents == null)) {
        incomplete.add(currency);
        continue;
      }

      if (history.isEmpty && opening == null) continue;
      openings.update(currency, (value) => value + (startValue ?? 0),
          ifAbsent: () => startValue ?? 0);
      for (final balance in history) {
        final change = balance.netMarketFlowsCents!;
        marketChanges.update(currency, (value) => value + change,
            ifAbsent: () => change);
      }
    }

    return [
      for (final item in marketChanges.entries)
        if (!incomplete.contains(item.key))
          InvestmentReturn(item.key, item.value, openings[item.key] ?? 0),
    ];
  }

  void _requireSuccess(Map<String, dynamic> response) {
    if (response['success'] != true) {
      throw InvestmentLoadException(
          unauthorized: response['error'] == 'unauthorized');
    }
  }
}
