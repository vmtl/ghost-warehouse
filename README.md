# Ghost Warehouse | Operations Intelligence

**Independent data engineering, analytics and applied data science portfolio**

Ghost Warehouse models a fictional automotive performance-parts distribution operation, from transactional demand, procurement and inventory to reconciled reporting and evidence-based policy decisions. The project combines Python simulation, PostgreSQL, SQL modeling, controlled experiments and a Next.js / TypeScript analytical application.

[Public portfolio](https://ghost-warehouse.vercel.app/) · [Release candidate (PR #9)](https://github.com/vmtl/ghost-warehouse/pull/9) · [Employer review guide](docs/portfolio/reviewer-guide.md) · [Run locally](docs/portfolio/local-review.md) · [Architecture](docs/portfolio/architecture.md)

> **Release status:** Portfolio Edition v2.0 is a development release candidate, not yet verified in production. The public URL may display the earlier release. The archived application builds without Neon. Live database-backed routes are separate.
>
> All business data and financial outcomes are synthetic. No affiliation with BMW, proprietary employer data, actual company revenue or realized savings is represented.

## Results at a glance

| Controlled study | Observed synthetic result | Evidence |
| --- | --- | --- |
| December receiving optimization | +29.27% received units; +14.01% shipped orders; −12.61% closing backlog | [Original matched archive](https://github.com/vmtl/ghost-warehouse/blob/8f3513eb8aa8416b70b1d52693265b75866a720c/data/portfolio/receiving-experiment.json) |
| Financial outcomes | $7.03M modeled shipment revenue; $1.79M modeled operating income in optimized December arm | [Financial workspace data](app/financial-intelligence/financial-evidence.json) |
| Predictive replenishment | Static policy retained: 2,371 vs 2,157 shipped orders and lower procurement commitments | [Original final archive](docs/evidence/predictive-replenishment-2026-01-30.json) |
| Indexed SQL benchmark | Median batch query 376.907 ms → 3.589 ms, 17,135 equivalent result rows | [Benchmark evidence](docs/evidence/annual-order-line-performance-2025-12-30.json) |
| Deterministic replay | 12/12 normalized entity fingerprints matched | [Replay evidence](docs/evidence/deterministic-replay-2025-12-01.json) |
| Dimensional and quality design | 41 selected schema definitions, 26 quality rules, 10 lineage mappings | [Schema](app/data-engineering/schema-evidence.json) · [Engineering evidence](app/data-engineering/engineering-evidence.json) |

The receiving study combines orientation-aware placement with demand-prioritized receiving; it does not isolate individual effects. SQL benchmark timings are component-level server execution, not end-to-end replay speedup. Financial figures are modeled, not accounting results.

## Application walkthrough

Start with the Command Center, then use the shared module navigation to explore a specific discipline. These paths describe the release candidate and work in the local archived application.

| Workspace | Route | What to review |
| --- | --- | --- |
| Employer portfolio | `/`, `/portfolio` | Case studies, skills and evidence |
| Warehouse Command Center | `/command-center` | Overview and module navigation |
| Historical operations | `/archived-operations` | Matched KPIs, date filters, charts and CSV |
| Receiving & storage | `/receiving-intelligence` | Inbound flows, capacity and placement policy |
| Inventory & ICQA | `/inventory-intelligence` | Count work queue, ledger checks, hypothetical variance |
| Financial intelligence | `/financial-intelligence` | Modeled margins, commitments, sensitivity |
| Predictive research | `/predictive-research` | Forecast methods, policy experiment, reorder lab |
| Data Engineering Explorer | `/data-engineering` | Schema, SQL/Python examples, ETL and lineage |
| Pipeline Control Center | `/pipeline-control` | Checkpoints, reproducibility and benchmark evidence |
| Research Evidence Library | `/research-library` | Eight evidence records, 30 source references |

[Browser screenshots from the passed pre-masthead checkpoint](https://github.com/vmtl/ghost-warehouse/actions/runs/47369790597/artifacts/15859074052) (44 initial-viewport screenshots; GitHub sign-in and retention apply). [Screenshot review guide](docs/portfolio/local-review.md#browser-review-and-screenshots) explains how to regenerate current captures. The latest branding is not shown in that older artifact.

## Architecture

```mermaid
flowchart LR
  A[Python simulation] --> B[PostgreSQL operational transactions]
  B --> C[Inventory movement ledger]
  C --> D[SQL reporting and reconciliation]
  C -. isolated development .-> E[Dimensional warehouse and ETL]
  E --> F[Quality rules and lineage]
  D --> G[Archived research evidence]
  F --> G
  G --> H[Static Next.js workspaces]
  D --> I[Separate live database routes]
  J[GitHub Actions validation] --> G
  J --> H
```

The ledger is the authoritative quantity source. Historical operating days use independent transactions and replay coordination. The archive path uses preserved, version-controlled JSON and pure browser calculations; it does not require a live PostgreSQL session. The dimensional model and replay performance implementations are preserved on pinned development checkpoints rather than represented as active production ETL.

[Detailed architecture and data boundaries](docs/portfolio/architecture.md)

## Technical capabilities

| Discipline | Evidence of implementation |
| --- | --- |
| Data engineering | Relational constraints, fact/dimension grains, SCD 1/2 design, incremental watermarks, lineage, reconciliation |
| Data analytics | SQL aggregations, inventory snapshots, matched KPI comparisons, daily drill-down and CSV |
| Applied data science | Chronological evaluation design, moving averages, pooled linear model, Croston/SBA/TSB, policy selection |
| Business intelligence | Operational and financial scorecards, procurement exposure, modeled cost sensitivity |
| Software engineering | Python, TypeScript, React, Next.js, GitHub Actions, automated regression and browser acceptance |

**Stack:** Python 3.11 · PostgreSQL / Neon · SQL · Next.js 16 · React 19 · TypeScript · node-postgres · GitHub Actions · Playwright · Vercel.

## Reproduce the archive locally

Use Node.js 22. From the release candidate checkout:

```bash
npm install --no-audit --no-fund
npm run build
npm run start -- --hostname 127.0.0.1 --port 3100
```

Open http://127.0.0.1:3100/ in a browser. No database credentials are needed for the archived routes listed above. See the [local review guide](docs/portfolio/local-review.md) for the exact branch, test commands, screenshot generation and Windows notes. Do not run historical simulation or database migrations against a production database.

## Validation and provenance

- 954 selected numeric values across 106 scenario-day records matched the original receiving and replenishment archives at the evidence-audit checkpoint.
- 28 distinct pinned source files and eight associated historical workflow runs were verified in that audit; these counts overlap with the library's 30 reference entries.
- 32 analytical tests, Python regression, fulfillment pilot and production build passed at the prior release checkpoint. All 44 viewport checks and the interaction/runtime suite passed at commit `a0cdb10`.
- The new scroll-collapsing masthead has additional browser acceptance assertions; final candidate validation and deployment are separate gates.
- Archived research checks belong to different experiments and can include inherited history. They must not be added together as unique validations.

[CI workflows](.github/workflows/) · [Cross-workspace integrity tests](tests/evidence_integrity.test.mjs) · [Browser acceptance suite](tests/layout_review.mjs) · [Release candidate notes](docs/portfolio/release-v2.0.md)

## Repository map

| Location | Purpose |
| --- | --- |
| [app/](app/) | Static analytical workspaces and separate live application |
| [lib/](lib/) | Reporting and database integration |
| [scripts/](scripts/) | Simulation and automation |
| [sql/](sql/) | Operational schema and reporting |
| [tests/](tests/) | Python and TypeScript verification |
| [docs/evidence/](docs/evidence/) | Preserved historical evidence |
| [docs/portfolio/](docs/portfolio/) | Employer guide, architecture, reproducibility and release notes |

## Scope and limitations

The simulation represents 2,500 SKUs, 8,000 locations (7,600 eligible active non-secure locations in the receiving comparison), 75 employees, 30 suppliers and 60 customers. Geometry and packaging assumptions are illustrative. Physical observations are absent in the one-day ICQA integration; count accuracy is unavailable. No per-model numerical forecasting leaderboard is preserved. Live incremental ETL, full annual materialization and live database-backed dashboards are outside this archive's release acceptance. Procurement commitments are not cash expenses; modeled operating income is not realized profit.

[Detailed prior development documentation](docs/portfolio/development-history.md) · [Financial model assumptions](docs/financial-model.md) · [Research evidence index](app/research-library/evidence-index.json)

This project extends practical warehouse operations, reporting, SQL and Python experience into an independently developed data platform. It is designed for data analyst, BI analyst, data engineering, supply chain analytics and applied data science review.

## Offline Excel reporting

[Executive Operations Intelligence](/app/excel-reporting/page.tsx) adds a standalone management scorecard, daily trends and financial what-if analysis. See [artifact documentation](artifacts/excel/README.md) and [source manifest](artifacts/excel/source_manifest.json). Workbook publication and native Microsoft Excel acceptance are separate release gates.
