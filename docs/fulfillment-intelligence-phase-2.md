# Fulfillment Intelligence — Phase 2: Predictive Analytics

Planning record — 2026-11-28. Status: proposed roadmap approved for documentation; predictive implementation has not begun. Phase numbering here refers to the analytics roadmap, not the earlier warehouse construction phases in README.

## Phase 1 context and handoff

The production Fulfillment dashboard combines descriptive metrics, deterministic diagnostics, backlog aging, SKU shortages and inbound coverage, modeled picking capacity, an order explorer, equal-length operating-period comparisons and an exception monitor. Reporting uses restricted Neon PostgreSQL views and read-only server queries; Next.js is deployed through Vercel. The simulation remains unchanged.

At the planning cutoff (five completed operating days, Nov 24–28, Central time), observed synthetic reporting totals were 1,802 incoming orders, 725 shipments, 1,077 net backlog growth, 332 backorders aged at least 72 hours, 3,489 shortage units and 9.6% modeled picking utilization. Current shipped totals include 25 pilot orders; completed-day totals exclude pilot. These are historical observations, not forecasts. Inbound coverage does not guarantee fulfillment.

Relevant implementation history:
- SQL migrations: `sql/fulfillment_intelligence_backlog.sql`, `sql/fulfillment_inventory_constraints.sql`, `sql/fulfillment_picking_capacity.sql`, `sql/order_explorer.sql`.
- Application: `lib/reporting.ts`, `lib/explorers.ts`, `app/ui.tsx`, `app/explorers.tsx`.
- Production verification checkpoints: order explorer 172731a; period comparison 424d9a3; exception monitor d44cc23.
- Remaining Phase 1 closure: regression tests, browser/mobile checks, final integrity reconciliation and methodology documentation. Live HTTP/content checks have passed for the above checkpoints; these are not exhaustive UI tests.

## Proposed development sequence

| Stage | Deliverable | Method and limitations |
|---|---|---|
| 2.1 Demand | 7, 14, 30 operating-day forecasts | Begin with historical mean and naive baselines; consider weekday effects only after sufficient observations. Quantify uncertainty only when supported. |
| 2.2 Backlog | Project outstanding orders | Opening backlog + forecast demand − forecast shipments, bounded at zero. Shipment assumptions must reflect stock and modeled capacity; distinguish scenarios from calibrated predictions. |
| 2.3 Inventory risk | SKU-level shortage risk and projected timing | Current stock, outstanding demand, expected receipts and estimated future SKU demand. Expected receipts are uncertain; sparse SKU history may require aggregation. |
| 2.4 Capacity | Project picking workload and coverage | Estimate pick minutes from forecast workload and observed modeled task durations; compare against current scheduled minutes and shift coverage. Not actual employee productivity. |
| 2.5 Validation | Actual-versus-forecast reporting | Rolling-origin backtesting, MAE, signed bias, baseline comparisons, interval coverage when applicable; report sample size and horizon. |

## Proposed architecture

Use SQL for reproducible as-of feature extraction and Python for baseline forecasting and evaluation. Store immutable dated forecast runs in Neon, with model/version, training cutoff, target operating date, horizon, point estimate, optional bounds and run status. Store evaluation results separately, join to completed actuals only after the target date, and expose restricted reporting views to a dedicated Predictive Intelligence dashboard. Integrate with the existing completed-day pipeline only after independent tests; no paid service or simulation changes without discussion.

## Data sufficiency and leakage controls

Five completed days are insufficient to establish dependable models, weekday seasonality, calibrated intervals or meaningful long-horizon accuracy. Build infrastructure first; display insufficient history where needed. Set model-specific minimum training and evaluation requirements before release, not arbitrary claims of reliability. Use only information available at each forecast origin, exclude future random outcomes and future actuals, preserve forecast vintages, and use chronological rather than random splits. Operating dates follow America/Chicago, excluding Sundays and pilot activity. Historical inventory/roster features require genuine as-of snapshots or explicitly documented limitations.

## Acceptance criteria

- Close Phase 1 verification and documentation before production release.
- Reconcile features and actuals against Neon; test missing/zero data, date boundaries, insufficient history and reproducibility.
- Demonstrate baseline forecasts and chronological evaluation without leakage.
- Label estimates, scenarios, assumptions and uncertainty clearly; do not fabricate accuracy or improvement.
- Preserve existing dashboards, least privilege and operational records; verify CI and production deployment.
- Document decisions, model versions, failures and changes as implementation progresses.

Next implementation milestone: audit available historical features and design forecast run storage and baseline demand pipeline. No predictive code, schema or scheduled jobs are created by this planning record.
