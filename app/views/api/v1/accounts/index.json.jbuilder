# frozen_string_literal: true

if params[:balance_dates] == "true"
  dates = Balance.where(account_id: @accounts.map(&:id)).group(:account_id).maximum(:date)
end

json.accounts @accounts do |account|
  json.partial! "account", account: account
  json.balance_date dates[account.id] if dates
end

json.pagination do
  json.page @pagy.page
  json.per_page @per_page
  json.total_count @pagy.count
  json.total_pages @pagy.pages
end
