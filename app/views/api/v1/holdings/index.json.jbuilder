# frozen_string_literal: true

if params[:portfolio_view] == "history"
  # Charts only need quantities and valuations. Avoid replaying tax lots and
  # cost basis for every historical day of a multi-year chart.
  json.holdings @holdings do |h|
    json.extract! h, :id, :date, :currency
    json.qty h.qty.to_s("F")
    json.price h.price.to_s("F")
    json.amount h.amount.to_s("F")
    json.security { json.extract! h.security, :id, :ticker, :name }
  end
else
  lots = Holding.open_lots_for(@holdings.to_a)
  snapshot = params[:portfolio_view] == "positions"
  family_currency = Current.family.currency if snapshot
  rates = {}
  quote_dates = {}
  json.holdings @holdings do |holding|
    json.partial! "holding", holding: holding, lots: lots[holding.id]
    if snapshot
      json.amount_decimal holding.amount.to_s("F")
      json.average_cost_decimal holding.avg_cost&.amount&.to_s("F")
      rate_key = [ holding.currency, holding.date ]
      rate = if holding.currency == family_currency
        1
      else
        rates.fetch(rate_key) do
          rates[rate_key] = ExchangeRate.find_by(from_currency: holding.currency, to_currency: family_currency, date: holding.date)&.rate
        end
      end
      if rate && ExchangeRate.valid_rate?(rate)
        json.reporting_currency family_currency
        json.reporting_amount (holding.amount * rate).to_s("F")
      end
      quote_date = if holding.account_provider_id
        holding.date
      else
        key = [ holding.security_id, holding.currency, holding.date, holding.price ]
        quote_dates.fetch(key) do
          quote_dates[key] = holding.security.prices.where(currency: holding.currency, price: holding.price, carried_forward: false)
            .where("date <= ?", holding.date).maximum(:date)
        end
      end
      # A calculated weekend position can carry the broker close even when
      # the public price feed has no matching Friday quote.
      if !holding.account_provider_id && holding.date.on_weekend?
        friday = holding.date.prev_occurring(:friday)
        if (!quote_date || quote_date < friday) && Holding.where(
          account_id: holding.account_id, security_id: holding.security_id, date: friday,
          currency: holding.currency, price: holding.price, qty: holding.qty
        ).where.not(account_provider_id: nil).exists?
          quote_date = friday
        end
      end
      json.price_date quote_date
    end
  end
end

json.pagination do
  json.page @pagy.page
  json.per_page @per_page
  json.total_count @pagy.count
  json.total_pages @pagy.pages
end
