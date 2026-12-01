# Ghost Warehouse — Data Engineering & Warehouse Analytics Case Study

**Status:** In development · **Project type:** Simulated warehouse operations and analytics platform · **Stack:** Python, PostgreSQL (Neon), SQL, HTML/JavaScript, GitHub Actions

## Executive summary

Ghost Warehouse is a portfolio project that simulates warehouse activity and turns operational records into auditable analytics. Its objective is to demonstrate a complete data workflow: generating operational events, persisting them in PostgreSQL, checking inventory integrity, transforming records into reporting views, and presenting results in warehouse dashboards.

The project currently has three dashboard workstreams: **Operations**, **Inventory Control and Quality Assurance (ICQA)**, and **Receiving**. A separate labor productivity model supports the Operations dashboard. These features are in development, not a production warehouse deployment.

## Business problem

Warehouse teams need to answer operational questions using consistent data rather than disconnected spreadsheets:

- How many orders are entering and leaving the building, and is backlog growing?
- How much inbound inventory is received late, and what purchase orders remain outstanding?
- Do physical cycle counts match recorded inventory?
- What picking workload and route distance does the simulation estimate?

A key design requirement is to **distinguish verified observations from simulated estimates and missing data**.

## Architecture

```text
Historical scenario + simulation configuration
                 |
        Python day simulator
                 |
      Neon PostgreSQL (ghost)
                 |
   Integrity checks + SQL views
                 |
    Read-only Python HTTP APIs
                 |
      Browser-based dashboards
     /       |           \
Operations  ICQA       Receiving
```

The application is served locally during development. Public deployment, authentication, and full integration testing remain future work.

## Engineering work

### 1. Inventory integrity and fail-fast checks

The simulation compares expected product/location balances against `ghost.inventory_balance` and rejects invalid, duplicate, negative, or fractional quantities. On a mismatch, it raises an error and reports the latest relevant inventory movement for investigation. The intended rule is **zero unexplained variance**; discrepancies are not automatically adjusted away.

### 2. Cycle count audit and investigation workflow

A deterministic daily selection process plans up to 25 product/location cycle counts. Planned counts do **not** pretend a physical count occurred. Observed counts can be submitted as PASS or INVESTIGATE; investigations require documented root cause and resolution before becoming RESOLVED. A resolved discrepancy remains a failed accuracy match.

### 3. SQL reporting and dashboards

| Area | Reporting capabilities | Key qualification |
|---|---|---|
| Operations | New and shipped orders, backlog, inventory, receiving totals, modeled picking workload | Historical simulation metrics, not live facility telemetry |
| ICQA | Planned/completed counts, exact-match accuracy, unresolved discrepancies | Accuracy is **NULL** until at least one count is observed |
| Receiving | Received units, late receipts, outstanding PO units, destination locations | No separate putaway timestamp; placement speed cannot be calculated |
| Picking productivity | Completed pick tasks, estimated pick minutes and travel feet, tasks per estimated picking hour | Estimates are **not** observed employee labor hours |

The landing page links the three dashboards. Their APIs use read-only PostgreSQL transactions. Missing API data is shown as unavailable, not fabricated.

## Validation evidence — December 1, 2026

**Verified in an isolated Neon test branch:**
- ICQA schema and reporting views accepted test records: three planned counts, two observed counts, one shortage discrepancy. The resulting accuracy was **50%**; resolving the discrepancy reduced open investigations to zero but **did not** increase accuracy.
- The investigation flow left the existing inventory movement count unchanged at **2,977**.
- Seven additional SQL views for picking productivity, operations, and receiving were successfully created.
- Queries returned one ICQA summary row and one ICQA daily row, one Operations summary row, and one Receiving summary row.
- Operations and Receiving daily views returned zero rows, and Picking Productivity returned zero rows, because the isolated branch has not completed a simulated operating day.

**Committed but not yet verified end-to-end:**
- Three dashboard frontends, landing page, and local read-only API endpoints.
- Automated unit/regression tests and GitHub Actions workflows.
- A clean one-day simulation and browser-based integration test.

**Historical baseline from a separate prior simulation (not the current experimental branch):**
- 26 simulated operating days; **10,517** orders created, **4,983** shipped, and **5,534** backlogged.
- These historical results provide a baseline for further experiments, **not evidence that the current changes improved throughput**.

## Design decisions and tradeoffs

- **No fake inventory accuracy:** A planned count is not a physical observation; zero completed counts means accuracy is unavailable.
- **No silent inventory correction:** Discrepancies remain visible and require investigation.
- **Read-only dashboards:** Reporting is separated from inventory mutation.
- **Explicit model limitations:** Picking productivity is calculated from simulated durations, not real shift time.
- **Safe experimentation:** Test migrations and sample counts were applied only to an isolated Neon branch, not production.

## Remaining work and acceptance criteria

1. Run the Python unit and dashboard contract tests in CI; fix any failures.
2. Provision a fresh isolated Neon branch and apply migrations in order.
3. Execute one simulated operating day; verify daily operational records, 25 planned cycle counts (subject to eligible inventory), and NULL count accuracy before observations.
4. Exercise all dashboard API routes and browser pages against the test branch.
5. Verify data lineage, date handling, historical-vs-current overdue logic, and dashboard metric definitions.
6. Only after validation, publish a portfolio demo with suitable authentication and non-sensitive sample data.

## Portfolio takeaway

Ghost Warehouse demonstrates how operational experience can be translated into data engineering controls and actionable analytics: transactional inventory checks, deterministic sampling, SQL transformation layers, discrepancy workflows, and clear reporting contracts. The strongest current evidence is **working SQL reporting and an isolated ICQA database integration test**. Full simulation and application-level validation remain explicitly open.
