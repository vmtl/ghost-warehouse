# Ghost Warehouse | Operations Intelligence

An end-to-end data engineering and analytics portfolio simulating an automotive performance-parts distribution warehouse.

**[Live application](https://ghost-warehouse.vercel.app) · [Case studies](https://ghost-warehouse.vercel.app/case-studies) · [Implementation branch](https://github.com/vmtl/ghost-warehouse/tree/phase-5-operational-intelligence)**

## Project at a glance

Ghost Warehouse connects deterministic synthetic data generation, relational operational modeling, SQL reporting and decision-support analytics to a deployed web application. The conceptual facility spans 80,000 square feet, 2,500 SKUs and 8,000 storage locations.

All data and modeled financial outcomes are synthetic; this is not an employer dataset or a claim of realized savings. The project is independent of BMW and vehicle fitments are unverified.

## Architecture and stack

```mermaid
flowchart LR
 A[Python generators and CSVs] --> B[PostgreSQL / Neon]
 B --> C[SQL reporting and analytical views]
 C --> D[Next.js / TypeScript / React]
 D --> E[Vercel dashboard]
 C --> F[Case study evidence]
```

- Python: deterministic generation, loading and validation.
- PostgreSQL / Neon: operational schema, inventory movement ledger, reporting views and isolated analytical rehearsals.
- Next.js 16, React 19, TypeScript and node-postgres: application and database access.
- GitHub and Vercel: version control and deployment.

The application includes inventory, fulfillment, procurement, workforce, financial intelligence, predictive and prescriptive analytics, storage optimization, data quality and engineering views.

## Selected case studies

| Case study | Synthetic results | Technical evidence |
| --- | --- | --- |
| [Capacity optimization](https://ghost-warehouse.vercel.app/case-studies/capacity) | 8,000 locations audited; 6,960 corrected; 310 newly identified violations. Separate relocation experiment reduced violations from 1,055 to 89 (91.56%). | [Simulation SQL](https://github.com/vmtl/ghost-warehouse/blob/phase-5-operational-intelligence/sql/case_study_simulation.sql) |
| [Pipeline migration and governance](https://ghost-warehouse.vercel.app/case-studies/governance) | 19 additive schema changes reviewed; five aggregate reconciliation checks passed; release gate moved from HOLD to PASS. | [Reconciliation SQL](https://github.com/vmtl/ghost-warehouse/blob/phase-5-operational-intelligence/sql/pipeline_migration_reconciliation.sql) |
| [Loss prevention](https://ghost-warehouse.vercel.app/case-studies/loss-prevention) | $205,000 calibrated annual exposure; base scenario projects $46,672.57 first-year net benefit and 188.45% ROI. | [Simulation SQL](https://github.com/vmtl/ghost-warehouse/blob/phase-5-operational-intelligence/sql/case_study_simulation.sql) |

The capacity audit and relocation are separate experiments with matching aggregate baselines, not established row-level identity. Governance is a controlled rehearsal, not live pipeline telemetry. The $205,000 exposure is deliberately calibrated, not independently discovered; financial benefits depend on assumed intervention rates and costs.

## Reproducibility and repository guide

Use the implementation branch for the deployed analytical code. The numbered SQL files 001–013 describe the evolving schema and reporting layers; additional SQL files contain specialized analyses and dependencies. The case-study simulation was reproduced on an isolated Neon branch. Do not run experimental SQL against a production database.

- [SQL models and experiments](https://github.com/vmtl/ghost-warehouse/tree/phase-5-operational-intelligence/sql)
- [Python scripts](https://github.com/vmtl/ghost-warehouse/tree/phase-5-operational-intelligence/scripts)
- [Tests](https://github.com/vmtl/ghost-warehouse/tree/phase-5-operational-intelligence/tests)
- [Documentation](https://github.com/vmtl/ghost-warehouse/tree/phase-5-operational-intelligence/docs)

For the web application, use Node.js 22–24, install dependencies with `npm install`, configure the database connection for an initialized non-production database, then run `npm run dev`. Use `npm run typecheck` and `npm run build` for application checks. Never commit connection credentials. The historical setup notes below cover the initial foundation only, not a complete fresh deployment of every current analytical dependency.

## Historical implementation notes

The following phase notes preserve the original development milestones and commands. Statements about work not yet implemented or executed reflect the status at those historical milestones, not the current deployed application.

A **fictional** hybrid wholesale/retail BMW M performance parts warehouse simulation for data engineering, analytics, and BI case studies.

> Independent portfolio simulation. Not affiliated with, sponsored by, or endorsed by BMW. All starter SKU identifiers, product descriptions, prices, costs, and inventory assumptions are synthetic. Vehicle fitments are not verified.

## Phase 1 — foundation

- `docs/layout.md`: 80,000 sq ft conceptual warehouse with nine operating zones.
- `data/sample_products.csv`: 20 illustrative synthetic SKUs, not the target 2,500.
- `sql/001_schema.sql`: PostgreSQL 15+ operational schema, constraints, indexes, and inventory balance view.
- `sql/002_seed.sql`: reference data for facilities, zones, categories, fictional brands, and BMW M chassis codes.

## Local PostgreSQL setup

```bash
createdb ghost_warehouse
psql -d ghost_warehouse -v ON_ERROR_STOP=1 -f sql/001_schema.sql
psql -d ghost_warehouse -v ON_ERROR_STOP=1 -f sql/002_seed.sql
```

These SQL scripts have been committed but have **not yet been executed against a live PostgreSQL server**.

## Modeling notes

- Inventory on hand is calculated from a movement ledger, not from order counts.
- Application validation or stored procedures are still needed to enforce nonnegative inventory, valid movement endpoints, and order-state transitions.
- The product CSV is reference data only; the product importer and full catalog generator have not been implemented.
- No real BMW part numbers or verified product-to-vehicle compatibility claims are included.
- Wholesale contract pricing, employees, shipments, procurement, and analytics star schema are future work.

## Next steps

1. Build deterministic Python generators for the 2,500-SKU catalog and 8,000 storage locations.
2. Add inventory seeding and transactional simulation.
3. Add PostgreSQL integration tests and GitHub Actions validation.
4. Build inventory accuracy, fulfillment, and demand forecasting case studies.

## Phase 2 — 2,500-SKU synthetic catalog

- `data/products.csv`: 2,500 fictional product records with component category, product type, manufacturer, indicative synthetic costs/prices and **unverified** BMW chassis association.
- `scripts/generate_products.py`: deterministic Python generator (50 component families × 10 chassis codes × 5 fictional manufacturers).
- `sql/003_catalog_classification.sql`: adds product type and fitment status fields.
- `scripts/load_products.py`: PostgreSQL importer; requires `pip install psycopg[binary]` and `DATABASE_URL`.

Run in this order after initial setup:

```bash
psql -d ghost_warehouse -v ON_ERROR_STOP=1 -f sql/003_catalog_classification.sql
python scripts/generate_products.py
DATABASE_URL=postgresql:///ghost_warehouse python scripts/load_products.py
```

**Safety/accuracy:** These are hypothetical catalog offerings, not verified BMW-compatible products or real market prices. `OEM-style Replacement` describes a fictional replacement tier, **not** a genuine BMW OEM part. Brake fitments in particular require rotor, caliper, hub, wheel clearance, and vehicle-specific engineering checks. The generator has not been run against a production database.

## Phase 3 — 8,000 warehouse storage locations

- `data/locations.csv`: 8,000 deterministic location records (1,400 pallet rack, 4,000 small drawer, 1,600 shelving, 600 floor bays, 400 secure cabinets).
- `scripts/generate_locations.py`: regenerates location master data.
- `scripts/load_locations.py`: idempotent PostgreSQL location loader.
- `sql/004_storage_locations.sql`: adds physical slot attributes and constraints.
- `tests/test_locations.py`: count, uniqueness, capacity and committed-CSV consistency tests.
- `docs/layout.md`: facility plan, location dimensions, handling and storage rules.

```bash
python scripts/generate_locations.py
python -m unittest discover -s tests
psql -d ghost_warehouse -v ON_ERROR_STOP=1 -f sql/004_storage_locations.sql
DATABASE_URL=postgresql:///ghost_warehouse python scripts/load_locations.py
```

**Status:** Location master data has been committed, but no PostgreSQL deployment or physical product-to-location slotting has been executed. Storage capacities and weights are hypothetical, not real rack certifications.

## Phase 4 — synthetic opening inventory

- `scripts/stock_warehouse.py`: deterministic product package estimates, location compatibility checks and initial allocation.
- `data/product_packaging.csv`: 2,500 synthetic packaged dimension estimates.
- `data/initial_inventory.csv`: 2,500 opening receipt rows, reorder targets and extended cost.
- `sql/005_inventory_packaging.sql`: product package fields and reorder target table.
- `scripts/load_initial_inventory.py`: database importer for opening inventory, once PostgreSQL is configured.

**Snapshot:** 2,500 occupied addresses, 5,500 unoccupied addresses, 19,870 units, $2,958,702.02 in synthetic cost value. Slot occupancy is 31.25%, not volumetric utilization. Secure cabinet inventory is not yet allocated. These records are an illustrative opening stock position, not a simulated 24-month history.

To regenerate locally: `python scripts/stock_warehouse.py`.

To import after prior schema/seed/product/location steps:

```bash
psql -d ghost_warehouse -v ON_ERROR_STOP=1 -f sql/005_inventory_packaging.sql
DATABASE_URL=postgresql:///ghost_warehouse python scripts/load_initial_inventory.py
```

**Limitations:** Product package dimensions and weights are estimates. The location model uses simple unit counts; pallet positions represent one handling unit and do not yet track cases or units per pallet. Current checks validate per-record dimensional fit and unit-count limits, but not full real-world cube/stacking, actual rack load certification, or multi-SKU slotting. All opening inventory is synthetic. Database loader has not been executed against a PostgreSQL server.
