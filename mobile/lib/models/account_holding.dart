import '../utils/json_parsing.dart';

class AccountHolding {
  final String id;
  final DateTime date;
  final String quantity;
  final String price;
  final String amount;
  final String currency;
  final String? ticker;
  final String? securityId;
  final String? averageCost;
  final String? securityName;
  final String? amountDecimal;
  final String? averageCostDecimal;
  final String? reportingCurrency;
  final String? reportingAmount;
  final DateTime? priceDate;

  String get displayTicker => (ticker ?? '')
      .trim()
      .replaceFirst(RegExp(r'^CRYPTO:', caseSensitive: false), '')
      .trim();

  AccountHolding({
    required this.id,
    required this.date,
    required this.quantity,
    required this.price,
    required this.amount,
    required this.currency,
    this.ticker,
    this.securityId,
    this.averageCost,
    this.securityName,
    this.amountDecimal,
    this.averageCostDecimal,
    this.reportingCurrency,
    this.reportingAmount,
    this.priceDate,
  });

  factory AccountHolding.fromJson(Map<String, dynamic> json) {
    final securityJson = json['security'];
    final security = securityJson is Map<String, dynamic> ? securityJson : null;

    return AccountHolding(
      id: json['id'].toString(),
      date: JsonParsing.parseRequiredDateTime(json['date'], 'account holding'),
      quantity: JsonParsing.parseRequiredString(
        json['qty'],
        'account holding quantity',
      ),
      price: JsonParsing.parseRequiredString(
        json['price'],
        'account holding price',
      ),
      amount: JsonParsing.parseRequiredString(
        json['amount'],
        'account holding amount',
      ),
      currency: JsonParsing.parseRequiredString(
        json['currency'],
        'account holding currency',
      ),
      ticker: JsonParsing.parseString(security?['ticker']),
      securityId: JsonParsing.parseString(security?['id']),
      averageCost: (json['lots'] is List &&
              (json['lots'] as List).any((lot) =>
                  lot['unit_cost'] == null &&
                  double.tryParse('${lot['qty']}') != 0))
          ? null
          : JsonParsing.parseString(json['avg_cost']),
      amountDecimal: JsonParsing.parseString(json['amount_decimal']),
      averageCostDecimal: JsonParsing.parseString(json['average_cost_decimal']),
      reportingCurrency: JsonParsing.parseString(json['reporting_currency']),
      reportingAmount: JsonParsing.parseString(json['reporting_amount']),
      priceDate: JsonParsing.parseDateTime(json['price_date']),
      securityName: JsonParsing.parseString(security?['name']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date.toIso8601String(),
        'qty': quantity,
        'price': price,
        'amount': amount,
        'currency': currency,
        'avg_cost': averageCost,
        'amount_decimal': amountDecimal,
        'average_cost_decimal': averageCostDecimal,
        'reporting_currency': reportingCurrency,
        'reporting_amount': reportingAmount,
        'price_date': priceDate?.toIso8601String(),
        'security': {
          'id': securityId,
          'ticker': ticker,
          'name': securityName,
        },
      };
}
