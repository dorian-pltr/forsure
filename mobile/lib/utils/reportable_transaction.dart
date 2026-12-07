import '../models/transaction.dart';

/// Kinds the income statement leaves out of income and spending
/// (`Transaction::BUDGET_EXCLUDED_KINDS`).
const Set<String> cashFlowExcludedKinds = {
  'funds_movement',
  'one_time',
  'cc_payment',
};

/// Whether [transaction] counts in the cash flow report, as far as the
/// transactions index says. Fields an older server leaves out don't filter.
bool countsInCashFlow(Transaction transaction) {
  if (transaction.excluded == true) return false;
  if (transaction.splitParent == true) return false;
  final kind = transaction.kind;
  return kind == null || !cashFlowExcludedKinds.contains(kind);
}

/// Whether the report counts [transaction] as income. Loan payments and
/// investment contributions are outflows whatever their sign
/// (`IncomeStatement::ScopedTransactionsQuery#classification_sql`); other
/// rows follow the amount's sign, so a refund still shows as money in.
bool isCashFlowIncome(Transaction transaction) {
  switch (transaction.kind) {
    case 'loan_payment':
    case 'investment_contribution':
      return false;
  }
  return transaction.isIncome;
}
