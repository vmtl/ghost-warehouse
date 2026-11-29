# Financial intelligence model

Apply SQL in order: financial_sales_daily.sql, financial_product.sql, financial_cost_models.sql, financial_forecast.sql.

All values are simulated USD. Shipment revenue is a recognition proxy, not cash receipts. COGS and inventory use current catalog costs, not historical cost layers. Daily P&L includes completed operations days only; pilot shipments outside those days are excluded. Scheduled labor assumes all active employees work their full shifts each operating day; no actual attendance or overtime. Default expense assumptions are illustrative, not benchmarks. Carrying costs are separate from P&L to avoid double counting. Facility costs use annual rate divided by 365 per completed operating day; non-operating-day accruals are not modeled.

Forecast uses trailing up to 28 completed operating days, with 7 and 30 operating-day horizons and sales volume factors 0.8, 1.0, 1.2. COGS, freight and packaging scale with volume; labor and facility costs remain constant. Projections do not enforce inventory or capacity constraints and are provisional below 14 days. No statistical confidence interval or accuracy claim. Budget-versus-actual and persisted forecast evaluation remain future work.

Validation snapshot through 2026-11-28: five completed operating days, 725 shipments, revenue $748,915.43, modeled operating income $141,730.05. All recorded shipments: 750, revenue $761,377.16. Difference: 25 pilot shipments on November 23. Six forecast rows; baseline 30-day income $850,380.30. Production migration and application-role testing pending.
