import 'package:http/http.dart' as http;

import '../models/account.dart';
import 'portfolio_report.dart';
import 'portfolio_reader.dart';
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

  Future<PortfolioReport> report(List<InvestmentAccount> wallets, String token,
          DateTime? start, DateTime end, {bool Function()? cancelled}) =>
      PortfolioReport.load(
          PortfolioReader(_client, token, cancelled: cancelled),
          wallets,
          start,
          end);

  void _requireSuccess(Map<String, dynamic> response) {
    if (response['success'] != true) {
      throw InvestmentLoadException(
          unauthorized: response['error'] == 'unauthorized');
    }
  }
}
