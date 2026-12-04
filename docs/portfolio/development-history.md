# Prior development README

Preserved at checkpoint `22a42af`. This is historical documentation; use the current README and release notes for current review instructions. Relative links in the historical copy are adjusted to the repository root.

# Ghost Warehouse | Operations Intelligence

**An end-to-end data engineering and warehouse analytics portfolio project.**

Ghost Warehouse models a fictional automotive performance-parts distribution operation, from customer demand and purchase orders to inventory, fulfillment, financial reporting and analytical decision support. It demonstrates how operational transactions can become reliable business intelligence through Python, PostgreSQL, SQL, validation and a deployed Next.js application.

[Explore the employer portfolio](https://ghost-warehouse.vercel.app/) · [Warehouse Command Center](https://ghost-warehouse.vercel.app/command-center) · [Interactive archived dashboard](https://ghost-warehouse.vercel.app/archived-operations) · [Data Engineering Explorer](https://ghost-warehouse.vercel.app/data-engineering) · [Operations dashboard (requires Neon)](https://ghost-warehouse.vercel.app/operations) · [Existing case studies](https://ghost-warehouse.vercel.app/portfolio#case-studies) · [Repository evidence](#selected-project-results)

> Independent portfolio simulation. All business data and financial outcomes are synthetic. No affiliation with BMW; no proprietary employer data, verified vehicle fitments, actual company revenue or realized savings are represented.

## Project scope

| Entity | Simulated scale |
| --- | ---: |
| Product SKUs | 2,500 |
| Warehouse locations | 8,000 |
| Employees | 75 |
| Suppliers | 30 |
| Customers | 60 |

The warehouse models demand generation, receiving, storage placement, inventory allocation, picking, shipping, backorders and replenishment. Facility geometry and product packaging assumptions are illustrative, not engineering certifications.

## Selected project results

### 1. Receiving and storage optimization

A controlled December 2025 simulation compared fixed-orientation, chronological receiving with orientation-aware placement and demand-prioritized receiving. Both arms received the same 10,517 customer orders over 26 operating days.

| KPI | Control | Optimized | Change |
| --- | ---: | ---: | ---: |
| Shipped orders | 4,983 | 5,681 | +14.01% |
| Shipped units | 23,605 | 28,197 | +19.45% |
| Received units | 17,406 | 22,501 | +29.27% |
| Closing order backlog | 5,534 | 4,836 | −12.61% |
| Cumulative receiving deferrals | 140,536 | 93,244 | −33.65% |

Both arms passed 608 reconciliation checks. The optimized strategy also produced 704 additional empty locations. The interventions were combined, so their separate causal effects were not isolated. Deferrals are cumulative daily observations, not unique units.

[Archived experiment data](https://github.com/vmtl/ghost-warehouse/blob/8f3513eb8aa8416b70b1d52693265b75866a720c/data/portfolio/receiving-experiment.json) · [Experiment implementation](https://github.com/vmtl/ghost-warehouse/tree/5cbe69be215c144978daa1e562d897afb446ac68)

### 2. Dimensional warehouse and data quality

The selected source catalog documents six core dimensions, seven core fact tables and supporting historical snapshot and metadata tables. It implements historical inventory snapshots, SCD Type 1 and Type 2 handling, ETL watermarks, lineage and 26 data quality rules.

The archived explorer validates the selected schema catalog and a portable SQL example. Live initial loads, incremental refresh behavior and full-year materialization are outside the current release acceptance scope. This is a separately developed analytical model, not a claim that every public dashboard uses it.

[Dimensional schema](https://github.com/vmtl/ghost-warehouse/blob/8f3513eb8aa8416b70b1d52693265b75866a720c/sql/025_dimensional_warehouse.sql) · [ETL SQL](https://github.com/vmtl/ghost-warehouse/blob/8f3513eb8aa8416b70b1d52693265b75866a720c/sql/026_dimensional_load.sql) · [Validation SQL](https://github.com/vmtl/ghost-warehouse/blob/8f3513eb8aa8416b70b1d52693265b75866a720c/sql/027_dimensional_validation.sql)

### 3. Predictive replenishment: an evidence-based decision

A 27-operating-day experiment compared static procurement with demand-driven replenishment using recent demand history, supplier lead times and statistical safety stock.

| KPI | Static | Predictive |
| --- | ---: | ---: |
| New customer orders | 6,178 | 6,178 |
| Shipped orders | 2,371 | 2,157 |
| Procurement value | $6.37M | $11.07M |
| Modeled operating income | $297,426 | $211,153 |
| Closing backlog | 8,643 | 8,857 |

The predictive strategy performed worse overall, despite some late-period improvement. Static replenishment remained the approved policy. The experiment demonstrates model evaluation, cost-benefit analysis and the decision not to deploy an underperforming policy.

[Archived experiment results](../../docs/evidence/predictive-replenishment-2026-01-30.json) · [Experiment implementation](https://github.com/vmtl/ghost-warehouse/tree/db80ab2f6de751e54c69c2ce5b9891a76ec47e24)

### 4. Pipeline reliability and performance engineering

The deterministic replay experiment matched twelve normalized business fingerprints. A separate accelerated historical replay integration passed 700 reconciliation checks with zero failures and 163 automated tests; it used batch database operations, indexing and reduced round trips. The accelerated-only integration did not run a contemporaneous baseline and therefore does not establish an end-to-end speedup.

[Deterministic replay evidence](../../docs/evidence/deterministic-replay-2025-12-01.json) · [Accelerated integration evidence](https://github.com/vmtl/ghost-warehouse/blob/1220fc86e5aeeedde4b06929180768be730f3b3c/docs/evidence/annual-performance-approved.json) · [Workflow runs](https://github.com/vmtl/ghost-warehouse/actions)

### 5. Inventory control and financial analytics

Inventory auditing separates system quantities from independently observed physical counts. An isolated ICQA integration produced 25 planned cycle count assignments; no physical inventory accuracy improvement is claimed. The optimized December simulation produced $7.03M in modeled shipment revenue, $1.79M in modeled operating income and approximately 25.45% modeled operating margin. The selected daily archive does not preserve COGS or individual expense components. These are synthetic results, not realized company performance.

[ICQA integration evidence](../../docs/evidence/icqa-integration-2025-12-01.json) · [Financial model](../../docs/financial-model.md)

## Architecture

```mermaid
flowchart TD
    A[Deterministic Python simulation] --> B[Neon PostgreSQL operational schema]
    B --> C[Inventory movement ledger and transaction records]
    C --> D[SQL reporting views and reconciliation]
    D --> E[Next.js / TypeScript dashboards]
    E --> F[Vercel application]
    C -. isolated analytical development .-> G[Dimensional facts and dimensions]
    G --> H[ETL validation and analytical snapshots]
    I[GitHub Actions] --> A
    I --> D
    D --> J[Archived experiment evidence]
```

| Layer | Technology and responsibilities |
| --- | --- |
| Simulation and orchestration | Python, deterministic demand, GitHub Actions |
| Database | PostgreSQL / Neon, relational constraints, inventory ledger, transactional operations |
| Analytical modeling | SQL views, reconciliation, dimensional modeling in a separate development branch |
| Application | Next.js, TypeScript, React, node-postgres |
| Deployment and validation | Vercel, GitHub, Python unittest, CI |

The inventory movement ledger is the authoritative quantity source. Historical operating days use independent transactions and replay coordination to support recovery from interrupted runs.

## Explore the implementation

The default branch contains the existing application, SQL reporting and archived evidence. More recent analytical and replay implementations are maintained in isolated branches; their evidence is linked above rather than presented as already integrated into production.

| Area | Source |
| --- | --- |
| Web application | [app/](../../app/) · [lib/](../../lib/) |
| Operational and reporting SQL | [sql/](../../sql/) |
| Python automation | [scripts/](../../scripts/) |
| Automated tests | [tests/](../../tests/) |
| CI and workflow definitions | [.github/workflows/](../../.github/workflows/) |
| Historical evidence | [docs/evidence/](../../docs/evidence/) |
| Dimensional model | [Development checkpoint](https://github.com/vmtl/ghost-warehouse/tree/8f3513eb8aa8416b70b1d52693265b75866a720c) |
| Replay performance | [Development checkpoint](https://github.com/vmtl/ghost-warehouse/tree/1220fc86e5aeeedde4b06929180768be730f3b3c) |

The existing application includes inventory, fulfillment, procurement, workforce, financial intelligence, storage optimization, predictive and prescriptive analytics, data quality and engineering views. Its earlier case studies include [capacity optimization](https://ghost-warehouse.vercel.app/case-studies/capacity), [pipeline governance](https://ghost-warehouse.vercel.app/case-studies/governance) and [loss prevention](https://ghost-warehouse.vercel.app/case-studies/loss-prevention). These are separate synthetic rehearsals; calibrated exposure and hypothetical savings are not realized results.

## Run and review locally

Use Node.js 22. The archived portfolio, Command Center and analytical workspaces build and run without a database connection. Only the separate live database-backed routes require an initialized non-production PostgreSQL database and appropriate environment variables; never commit credentials.

```bash
npm install
npm run typecheck
npm run build
npm run dev
```

Python tests can be run from the repository root:

```bash
python -m unittest discover -s tests
```

Some tests and reporting routes require a correctly initialized database. A complete clean-room setup covering all analytical dependencies has not yet been verified. The [historical foundation instructions](https://github.com/vmtl/ghost-warehouse/blob/8d0f2c2c0cb3e9a03a10a37654b6891fe2d2d288/README.md) preserve original schema, seeding and loader commands; they are not a complete deployment guide. Run experiments only in isolated non-production databases.

## Current scope and limitations

- Synthetic simulation results demonstrate methods and engineering capabilities, not real-world warehouse outcomes.
- Forecasting is exploratory; intermittent demand, limited test dates and uncalibrated risk categories constrain interpretation.
- Physical counts are not fabricated; inventory accuracy requires observed counts.
- The dimensional warehouse and accelerated replay remain separately developed; full-year analytical materialization and production incremental refresh are not claimed.
- The employer-facing homepage renders archived evidence without a live PostgreSQL connection. The operational dashboard at /operations and related database-backed routes require Neon availability.

## Professional context

This project extends practical experience in warehouse operations, SQL, Python, automated reporting and business intelligence into an independently developed data platform. It is intended for data engineering, analytics, operations intelligence and supply chain analytics review.

## Archived operations intelligence

The static `/archived-operations` route uses the verified experiment snapshot. Date filters, policy comparisons, nine metrics, daily drill-down and CSV exports run in the browser without Neon. Test the analytical functions with `node --experimental-strip-types --test tests/archive_dashboard.test.mjs`. Closing backlog is a point-in-time snapshot; receiving deferrals are cumulative repeated observations; the shipment-to-demand ratio is not cohort fulfillment.

## Data Engineering Explorer

The static `/data-engineering` route documents selected source DDL, foreign-key relationships, lineage, quality rules and source-pinned code examples. Its portable archive SQL demonstration is independently executed in SQLite by `tests/test_engineering_explorer.py`; this is not a live PostgreSQL query or a production schema inventory.

## Warehouse Command Center

The static `/command-center` route is the unified archive workspace. It uses matched experiment data for its overview and links to available modules or explicitly labeled research evidence. The live dashboard remains separate. During consolidated release development, Vercel automatic builds are disabled only on the portfolio/data-engineering-explorer branch; remove that rule before preview verification.

## Pipeline Control Center

The static `/pipeline-control` route includes two 26-day receiving checkpoint histories (608 checks per arm), one-day deterministic fingerprint comparison, measured SQL component benchmark, separate accelerated-only integration validation, filtered quality rule registry and source-derived recovery guidance. All evidence is archived; no live database or scheduler is accessed. The indexed component benchmark is not an end-to-end replay speedup claim.

## ICQA & Inventory Intelligence

The static `/inventory-intelligence` workspace preserves 25 planned cycle-count assignments and null physical observations, supports search and CSV export, and exposes archived ledger integrity and matched daily inventory/storage snapshots. A clearly separated browser-only hypothetical variance lab illustrates count classification without persisting observations. Test with `node --experimental-strip-types --test tests/inventory_intelligence.test.mjs`.

## Receiving & Storage Intelligence

The static `/receiving-intelligence` route compares the two matched December receiving policies, including 19 selectable flow and snapshot metrics, date filters, daily inspection, storage occupancy and CSV exports. All 26 daily demand fingerprints and 608 archived audit results per arm were checked when constructing the snapshot. Closing stock and storage measures use the last selected date; repeated deferrals are daily observations, not distinct units. No live database is accessed.

## Financial Intelligence

The static `/financial-intelligence` route compares modeled shipment revenue, operating income, margins and procurement commitments in both matched experiments. Predictive-study inventory valuation, backlog value and modeled carrying cost are preserved; missing December measures remain null. Monetary calculations use integer cents. A browser-only per-shipment cost sensitivity lab changes hypothetical modeled income without writing data. Cost residual is not COGS; detailed expenses are not reconstructed. The live financial route remains separate.

## Predictive Research Center

The static `/predictive-research` route exposes 27 matched forward policy-evaluation days, full and final-six-day comparisons, 17 selectable operational and financial metrics, CSV export, source-linked forecasting methods and a hypothetical browser-only reorder-policy lab. No numerical model-score ranking is claimed. The 2,458 archived audit checks include inherited history; 1,242 checks relate to the 27 experiment dates across both arms. The static policy remained preferred over the full evaluation. No database access or purchasing changes.

## Research Evidence Library

The static `/research-library` route curates eight evidence records across operations research, inventory control, data science, engineering validation, data engineering and business intelligence. Each separates scope, findings, method, validation, decision and limitations and links pinned original artifacts or specific workflow runs. Search and category filters are browser-only. Historical audit totals overlap and must not be summed across studies.

## Responsive layout acceptance

The archive workspaces share module navigation with a current-page indicator. Narrow screens use contained horizontal chart/table scrolling, adaptive KPI grids and touch-sized controls. The web validation workflow starts the built Next.js application locally and runs Chromium at 1440, 768, 390 and 320 px widths across all 11 static routes. It checks document overflow, navigation, selected interactions and CSV export, and uploads viewport screenshots. Live database routes are deliberately excluded.

## Release evidence audit

At development checkpoint `82c9c45`, 954 selected numerical fields across 106 scenario-day records were compared to the original pinned receiving and replenishment archives; all matched. The audit confirmed the existence of 28 distinct pinned file references in the combined library, schema, engineering and portfolio evidence and successful completion of eight referenced historical workflow runs. Workflow conclusions do not independently re-execute the historical experiments. Cross-workspace consistency is checked automatically in `tests/evidence_integrity.test.mjs`. Historical data remains synthetic and frozen. The Chromium viewport review passed all 44 route/width checks; interaction acceptance is separate. No live database access was used.

## Archive brand masthead

All eleven archived routes share a centered, oversized Ghost Warehouse wordmark. During the first 120 pixels of scrolling it shrinks into a fixed upper-left masthead; scrolling back restores the centered brand. The page-specific semantic h1 remains intact. The reduced-motion preference switches between the two positions without interpolation. Live database routes are unchanged. Browser acceptance checks wordmark size hierarchy, centering, compact alignment and restoration at desktop and phone widths.
