import 'dart:math' as math;

import '../utils/amount_parser.dart';
import '../utils/json_parsing.dart';
import '../utils/split_math.dart';

class Account {
  final String id;
  final String name;
  final String balance;
  final int? balanceCents;
  final String? cashBalance;
  final int? cashBalanceCents;
  final String currency;
  final String? classification;
  final String accountType;
  final String? subtype;
  final String? status;
  final bool excludeFromReports;
  final String? institutionName;
  final String? institutionDomain;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? balanceDate;

  Account({
    required this.id,
    required this.name,
    required this.balance,
    this.balanceCents,
    this.cashBalance,
    this.cashBalanceCents,
    required this.currency,
    this.classification,
    required this.accountType,
    this.subtype,
    this.status,
    this.excludeFromReports = false,
    this.institutionName,
    this.institutionDomain,
    this.createdAt,
    this.updatedAt,
    this.balanceDate,
  });

  factory Account.fromJson(Map<String, dynamic> json) {
    return Account(
      id: json['id'].toString(),
      name: JsonParsing.parseRequiredString(json['name'], 'account name'),
      balance: JsonParsing.parseRequiredString(
        json['balance'],
        'account balance',
      ),
      balanceCents: JsonParsing.parseInt(json['balance_cents']),
      cashBalance: JsonParsing.parseString(json['cash_balance']),
      cashBalanceCents: JsonParsing.parseInt(json['cash_balance_cents']),
      currency: JsonParsing.parseRequiredString(
        json['currency'],
        'account currency',
      ),
      classification: JsonParsing.parseString(json['classification']),
      accountType: JsonParsing.parseRequiredString(
        json['account_type'],
        'account type',
      ),
      subtype: JsonParsing.parseString(json['subtype']),
      status: JsonParsing.parseString(json['status']),
      excludeFromReports: json['exclude_from_reports'] == true || json['exclude_from_reports'] == 1,
      institutionName: JsonParsing.parseString(json['institution_name']),
      institutionDomain: JsonParsing.parseString(json['institution_domain']),
      createdAt: JsonParsing.parseDateTime(json['created_at']),
      updatedAt: JsonParsing.parseDateTime(json['updated_at']),
      balanceDate: JsonParsing.parseDateTime(json['balance_date']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'balance': balance,
        'balance_cents': balanceCents,
        'cash_balance': cashBalance,
        'cash_balance_cents': cashBalanceCents,
        'currency': currency,
        'classification': classification,
        'account_type': accountType,
        'subtype': subtype,
        'status': status,
        'exclude_from_reports': excludeFromReports,
        'institution_name': institutionName,
        'institution_domain': institutionDomain,
        'created_at': createdAt?.toIso8601String(),
        'updated_at': updatedAt?.toIso8601String(),
        'balance_date': balanceDate?.toIso8601String(),
      };

  bool get isAsset => classification == 'asset';
  bool get isLiability => classification == 'liability';

  double get balanceAsDouble => balanceAmount ?? 0;
  double? get cashBalanceAmount {
    final units = cashBalanceCents;
    if (units != null) {
      return units / math.pow(10, SplitMath.currencyDecimals(currency));
    }
    final amount = cashBalance;
    if (amount == null) return null;
    try {
      final value = AmountParser.parse(amount, locale: 'en').value;
      return value.isFinite ? value : null;
    } on FormatException {
      return null;
    }
  }

  double? get balanceAmount {
    final units = balanceCents;
    if (units != null) {
      return units / math.pow(10, SplitMath.currencyDecimals(currency));
    }
    try {
      final amount = AmountParser.parse(balance, locale: 'en').value;
      return amount.isFinite ? amount : null;
    } on FormatException {
      return null;
    }
  }

  String get displayAccountType {
    switch (accountType) {
      case 'depository':
        return 'Bank Account';
      case 'credit_card':
        return 'Credit Card';
      case 'investment':
        return 'Investment';
      case 'loan':
        return 'Loan';
      case 'property':
        return 'Property';
      case 'vehicle':
        return 'Vehicle';
      case 'crypto':
        return 'Crypto';
      case 'other_asset':
        return 'Other Asset';
      case 'other_liability':
        return 'Other Liability';
      default:
        return accountType;
    }
  }
}
