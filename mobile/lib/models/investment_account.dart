import 'account.dart';
import 'account_holding.dart';

class InvestmentAccount {
  const InvestmentAccount(this.account, this.positions);

  final Account account;
  // Null records an unavailable snapshot. An empty list is a valid snapshot.
  final List<AccountHolding>? positions;
}
