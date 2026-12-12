import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';
import '../models/account.dart';
import '../models/transaction.dart';
import 'amount_parser.dart';
import 'money_masker.dart';
import '../services/portfolio_report.dart';

String displayMoney(BuildContext context, num value, String currency) {
  final format = NumberFormat.simpleCurrency(
      locale: Localizations.localeOf(context).toString(), name: currency);
  // Keep the precision of fractional assets and small investment amounts.
  if (value != 0 && value.abs() < 1) format.maximumFractionDigits = 8;
  return format.format(value);
}

String displayPositionQuantity(double quantity, String locale) {
  final magnitude = quantity.abs();
  if (magnitude >= 10000) {
    return NumberFormat.compact(locale: locale).format(quantity);
  }
  if (magnitude != 0 && magnitude < 0.0001) {
    return NumberFormat('0.###E0', locale).format(quantity);
  }
  final decimals = magnitude == 0 || magnitude >= 1
      ? 2
      : 3 - (math.log(magnitude) / math.ln10).floor();
  return (NumberFormat.decimalPattern(locale)..maximumFractionDigits = decimals)
      .format(quantity);
}

double? transactionDisplayAmount(Transaction transaction) {
  try {
    final amount = double.tryParse(transaction.amountDecimal ?? '') ??
        AmountParser.parse(transaction.amount, locale: 'en').value;
    if (!amount.isFinite) return null;
    return transaction.isIncome ? amount.abs() : -amount.abs();
  } on FormatException {
    return null;
  }
}

String displayMinorMoney(
    BuildContext context, int? units, String currency, String? fallback,
    {required bool hidden}) {
  final format = NumberFormat.simpleCurrency(
      locale: AppLocalizations.of(context).localeName, name: currency);
  if (units == null) return MoneyMasker.mask(fallback ?? '--', hidden: hidden);
  // Mask a fixed example before localization; group separators can be spaces.
  final amount = hidden ? (units < 0 ? -1 : 1) : units / minorScale(currency);
  return MoneyMasker.mask(format.format(amount), hidden: hidden);
}

String displayBalance(BuildContext context, Account account) {
  final amount = account.balanceAmount;
  return amount == null
      ? account.balance
      : displayMoney(context, amount, account.currency);
}

String? displayBalanceDate(BuildContext context, Account account) {
  final date = account.balanceDate;
  if (date == null) return null;
  final l = AppLocalizations.of(context);
  return l.valuationAsOf(DateFormat.yMMMd(l.localeName).format(date));
}

String accountTypeName(BuildContext context, Account account) {
  final l = AppLocalizations.of(context);
  return switch (account.accountType) {
    'depository' => l.bankAccountType,
    'credit_card' => l.creditCardType,
    'investment' => l.investmentType,
    'loan' => l.loanType,
    'property' => l.propertyType,
    'vehicle' => l.vehicleType,
    'other_asset' => l.otherAssetType,
    'other_liability' => l.otherLiabilityType,
    _ => account.displayAccountType,
  };
}

String displayDate(BuildContext context, String raw) {
  final date = DateTime.tryParse(raw);
  return date == null
      ? raw
      : DateFormat.yMMMd(Localizations.localeOf(context).toString())
          .format(date);
}
