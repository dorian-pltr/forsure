import '../utils/json_parsing.dart';

class AccountBalance {
  final String id;
  final DateTime date;
  final String currency;
  final String balance;
  final int? balanceCents;
  final int? endBalanceCents;
  final int? netMarketFlowsCents;
  final String? cashBalance;
  final int? cashBalanceCents;
  final bool provisional;
  final bool carriedForward;

  AccountBalance({
    required this.id,
    required this.date,
    required this.currency,
    required this.balance,
    this.balanceCents,
    this.endBalanceCents,
    this.netMarketFlowsCents,
    this.cashBalance,
    this.cashBalanceCents,
    this.provisional = false,
    this.carriedForward = false,
  });

  factory AccountBalance.fromJson(Map<String, dynamic> json) {
    return AccountBalance(
      id: json['id'].toString(),
      date: JsonParsing.parseRequiredDateTime(json['date'], 'account balance'),
      currency: JsonParsing.parseRequiredString(
        json['currency'],
        'account balance currency',
      ),
      balance: JsonParsing.parseRequiredString(
        json['balance'],
        'account balance',
      ),
      balanceCents: JsonParsing.parseInt(json['balance_cents']),
      endBalanceCents: JsonParsing.parseInt(json['end_balance_cents']),
      netMarketFlowsCents: JsonParsing.parseInt(json['net_market_flows_cents']),
      cashBalance: JsonParsing.parseString(json['cash_balance']),
      cashBalanceCents: JsonParsing.parseInt(json['cash_balance_cents']),
      provisional: json['provisional'] == true,
      carriedForward: json['carried_forward'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'currency': currency,
    'balance': balance,
    'balance_cents': balanceCents,
    'end_balance_cents': endBalanceCents,
    'net_market_flows_cents': netMarketFlowsCents,
    'cash_balance': cashBalance,
    'cash_balance_cents': cashBalanceCents,
    if (provisional) 'provisional': true,
    if (carriedForward) 'carried_forward': true,
  };
}
