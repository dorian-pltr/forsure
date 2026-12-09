# ForSure Roadmap

ForSure is an independent iOS wealth & personal finance companion for self-hosted [Sure](https://github.com/we-promise/sure).
Our guiding principle is **100% client-side wealth intelligence**: every feature below works directly against a standard self-hosted Sure server (`v2026.12+`) without requiring database migrations or backend forks.

---

## `v1.0.0` — Independent Launch & Wealth Projections *(Shipped)*
- [x] Independent Semantic Versioning (`MAJOR.MINOR.PATCH`, tags `forsure-vX.Y.Z`) decoupled from Sure server CalVer
- [x] Dedicated **Projections & FIRE** simulator pre-filled from live accounts and 12-month cash flow:
  - Interactive compound interest chart (initial capital, contributions, compound gains) with inflation-adjusted mode and inflection point
  - FIRE readiness & milestones (**Lean FIRE**, **Coast FIRE**, **FIRE**, **Fat FIRE**) with safe withdrawal rate & optional age targets
  - Deterministic **Monte Carlo** probability cones (**P10 / P25 / P50 / P75 / P90**) and FIRE success probability
  - Locally saved comparison scenarios
- [x] **Position Market Panel**: closing price history, period low/high, security metadata (exchange, country, website) and trade fees
- [x] Full English FlareStore catalog (`ForSure` alongside `Sure Original`) and repository rename to `dorian-pltr/forsure`

---

## `v1.1.0` — Fee Intelligence & Smart Rebalancing *(Current)*
- [x] **Fee Analyzer & Scanner**
  - Automatic aggregation of actual trading fees (`trades.fee`) and bank fee transactions across 1M / YTD / 1Y / All-Time
  - Ongoing cost scanner: built-in ETF TER dictionary (editable per security) + annual wrapper fees per account (weighted TER & yearly cost)
  - **Fee Drag Simulator**: 10/20/30-year compounded cost comparison showing lost wealth and extra months to FIRE
- [x] **Smart DCA Rebalancing & Type Grouping**
  - Built directly on existing Invest allocation targets: enter this month's investment amount and compute exact buy-only allocations to close drift without selling (plus full rebalance mode)
  - Concentration alerts (Top 1 / Top 3 weight, equities vs crypto split)
  - Added **By type** grouping in Invest Positions & Allocation and aligned Performance Return & Value curve styling

---

## `v1.2.0` — Global Wealth History, Risk Cockpit & Passive Income *(Planned)*
- [ ] **Home Net Worth History Chart**: interactive 1M / 3M / YTD / 1Y / All-Time curve with **Net / Gross / Financial** toggle directly on the Home screen
- [ ] **Risk & Performance Cockpit** (Invest → Performance):
  - Annualized volatility, **Max Drawdown** & underwater chart, Sharpe ratio
  - Monthly returns calendar heatmap & period attribution waterfall (*Start + Contributions + Market Gains + Income − Fees = End*)
- [ ] **Passive Income Tracker**: monthly dividend, interest, staking & funding breakdown, YoY comparison, Yield on Cost, and expense coverage gauge

---

## `v1.3.0` — Native Insights & Daily Financial Health *(Planned)*
- [ ] **Native Sure Insights** (`/api/v1/insights`): surface server-generated alerts (bank fees, idle cash, spending anomalies, milestones) with one-tap acknowledge
- [ ] **Safety Runway Widget**: liquid cash divided by average monthly expenses (months of emergency runway)
- [ ] **Subscriptions & Fixed Commitments Audit**: monthly/annual recurring cost overview powered by `/api/v1/recurring_transactions`
- [ ] **Tax-Adjusted Net Estimates**: optional local tax regime tag per portfolio (e.g. PEA / flat tax / tax-exempt) to toggle gross vs estimated after-tax unrealized gains

---

## Feedback & Contributions
Upstream server roadmap lives in [docs/roadmap.md](docs/roadmap.md). ForSure mobile ideas and bug reports are tracked in [Issues](https://github.com/dorian-pltr/forsure/issues).
