# frozen_string_literal: true

# An opt-in month keeps ordinary catalog reads unchanged. The controller has
# already limited this page of series to both readable account endpoints.
month = params[:occurrence_month].to_s
if month.match?(/\A\d{4}-(0[1-9]|1[0-2])\z/)
  first = Date.iso8601("#{month}-01")
  occurrences = RecurringOccurrence.where(family: Current.family, recurring_transaction: @recurring_transactions)
    .due_between(first, first.end_of_month).includes(:recurring_transaction, allocations: { entry: :account }).order(:due_on)
    .group_by(&:recurring_transaction_id)
  visible = Current.family.accounts.accessible_by(Current.user).pluck(:id).to_set
end

json.recurring_transactions @recurring_transactions do |recurring_transaction|
  json.partial! "recurring_transaction", recurring_transaction: recurring_transaction
  if occurrences
    json.bill recurring_transaction.amount.positive? && !recurring_transaction.transfer?
    json.occurrences occurrences.fetch(recurring_transaction.id, []) do |occurrence|
      json.due_on occurrence.due_on
      json.state occurrence.derived_state
      json.amount occurrence.resolved_expected_amount.to_s("F")
      json.currency occurrence.currency
      json.allocations occurrence.allocations.select { |a| a.entry && visible.include?(a.entry.account_id) } do |allocation|
        json.state allocation.state
        json.amount allocation.allocated_amount.to_s("F")
        json.date allocation.entry.date
        json.name allocation.entry.name
        json.account allocation.entry.account.name
      end
    end
  end
end

json.pagination do
  json.page @pagy.page
  json.per_page @per_page
  json.total_count @pagy.count
  json.total_pages @pagy.pages
end
