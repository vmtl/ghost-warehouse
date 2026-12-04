# Architecture and data boundaries

## System view

```mermaid
flowchart TD
  subgraph Operational simulation
    A[Python deterministic demand and daily orchestration] --> B[Orders, allocations, picking, shipping]
    A --> C[Purchase orders and receiving]
    B --> D[PostgreSQL signed inventory movements]
    C --> D
    D --> E[Inventory balance and SQL reporting views]
    E --> F[Reconciliation checks and daily checkpoint]
  end
  subgraph Analytical development
    D -. pinned experimental branch .-> G[Dimensions and facts]
    G --> H[Historical inventory snapshots]
    G --> I[ETL watermarks and lineage]
    I --> J[Data quality rules]
  end
  subgraph Employer archive
    F --> K[Versioned JSON experiment evidence]
    H -. source evidence .-> K
    J -. source evidence .-> K
    K --> L[Next.js static pages]
    L --> M[Browser filters, comparisons, labs, CSV]
  end
  E --> N[Live operational reporting routes]
  O[GitHub Actions] --> F
  O --> L
```

The architecture distinguishes three things: operational simulation, separately developed analytical structures, and the archived portfolio presentation. Dotted lines describe source or evidence relationships, not a live production pipeline.

## Layers and authoritative sources

| Layer | Responsibilities | Source |
| --- | --- | --- |
| Operational database | Business entities, primary/foreign keys, signed movement ledger | [Base schema](../../sql/001_schema.sql) |
| Fulfillment | Employees, allocations, tasks and events | [Operational schema](../../sql/006_operational_schema.sql) |
| Procurement | Purchase orders, lines, receipts | [Procurement schema](../../sql/009_procurement.sql) |
| Simulation | Historical daily transactions and deterministic workload | [Daily simulation](../../scripts/simulate_day.py) |
| Reporting | Database-backed operational reporting | [Reporting code](../../lib/reporting.ts) |
| Dimensional research | Six core dimensions, seven core facts, SCD history, sparse snapshots | [Pinned analytical DDL](https://github.com/vmtl/ghost-warehouse/blob/8f3513eb8aa8416b70b1d52693265b75866a720c/sql/025_dimensional_warehouse.sql) |
| ETL and governance | Watermarks, lineage, incremental load, validation | [ETL](https://github.com/vmtl/ghost-warehouse/blob/8f3513eb8aa8416b70b1d52693265b75866a720c/sql/033_incremental_etl.sql) · [Quality](https://github.com/vmtl/ghost-warehouse/blob/8f3513eb8aa8416b70b1d52693265b75866a720c/sql/034_data_quality.sql) |
| Portfolio | Frozen JSON, local aggregation and visual exploration | [Snapshot](../../app/portfolio/experiment-snapshot.json) · [Evidence index](../../app/research-library/evidence-index.json) |

## Archive semantics and lineage

```mermaid
flowchart LR
 A[Matched receiving original archive] --> C[Portfolio daily snapshot]
 B[Matched replenishment original archive] --> C
 A --> D[Receiving and inventory evidence]
 B --> E[Predictive evidence]
 C --> F[Financial evidence]
 B --> F
 C --> G[Command Center and historical operations]
 D --> H[Receiving and ICQA workspaces]
 E --> I[Predictive research]
 F --> J[Financial intelligence]
```

- Flows: receipts, shipments, new orders, procurement commitments and modeled income sum across selected operating dates.
- Snapshots: closing backlog, inventory value and location occupancy use the final selected operating date.
- Financial data: the dedicated financial workspace uses integer cents; procurement commitments are distinct from operating expenses and cash flow.
- Physical count observations: missing count quantity and variance are null, not zero.
- Policy experiments: match dates, demand fingerprints and incoming orders. Two policy arms are not two independent real-world warehouses.
- Browser labs: hypothetical inputs remain local and do not modify preserved observations.

## Deployment boundary

Static routes render without a database connection. Dynamic live routes, including `/operations` and `/api/reporting`, are separate and may be unavailable while Neon quotas are exhausted. The archived UI does not claim production ETL is running. Vercel deployment access and anonymous public acceptance are separate release requirements.

## Engineering evidence

The source catalog includes 41 selected table definitions, six code walkthroughs, 10 lineage mappings and 26 quality rules. It is not a full database introspection. The accelerated integration's 700 historical checks and 163 automated tests do not prove full-year completion or a controlled end-to-end speedup. The indexed SQL component benchmark has separately archived result equivalence. See [Research Evidence Library data](../../app/research-library/evidence-index.json).
