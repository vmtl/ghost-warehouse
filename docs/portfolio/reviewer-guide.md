# Employer review guide

Ghost Warehouse is an independent synthetic data platform, not a commercial warehouse system or employer dataset. The following routes are in the v2.0 release candidate. Use the [local review guide](local-review.md) if the public deployment is still on the prior release.

## Five-minute review

1. Open `/` and review the December receiving case study.
2. Launch `/command-center` and switch between receiving and replenishment scenarios.
3. Visit `/research-library`, expand the decision and limitations for the receiving study, then inspect its original evidence.
4. Choose one role-specific path below.

## Role-specific paths

| Target role | Suggested sequence | What the reviewer can evaluate |
| --- | --- | --- |
| Data analyst | Archived operations → Receiving → Inventory | KPI semantics, matched data, date filtering, trends, CSV and null handling |
| Business / BI analyst | Command Center → Financial → Research | Operational tradeoffs, modeled operating margin, cost sensitivity, defensible decisions |
| Data engineer | Data Engineering → Pipeline Control → Research | Relational modeling, ETL design, lineage, reconciliation, performance and reproducibility |
| Supply chain / operations analyst | Receiving → ICQA → Predictive | Storage constraints, receiving deferrals, inventory integrity and purchasing policies |
| Applied data science | Predictive → Financial → Research | Time-ordered evaluation, intermittent demand, policy outcome comparison, limitations |
| Software engineering | Repository tests → Command Center → Browser suite | TypeScript models, static rendering, regression tests and responsive UI |

## Suggested technical demonstrations

- **Receiving:** choose the full December study, compare 17,406 vs 22,501 received units and inspect closing storage. Then select the last seven operating days and export the matched CSV. Explain why stock snapshots are not summed and repeated deferrals are not unique units.
- **Pipeline:** compare the 12 normalized business fingerprints and review the covering-index SQL. The component benchmark is separate from the accelerated-only integration.
- **ICQA:** choose an archived assignment, enter a hypothetical count and inspect the variance. Physical observations and accuracy remain null; the calculator writes nothing.
- **Financial:** change incremental cost per shipped order, compare modeled operating income and explain why procurement commitments are not expenses.
- **Predictive:** compare all 27 operating days with the last six; use the hypothetical reorder lab. Static purchasing remained preferred on full-period results. Late-period improvement is exploratory, not proof of model stabilization.
- **Engineering:** inspect the selected table definitions, lineage and quality rules, then the portable SQLite demonstration. These are source-derived examples, not live production ETL.

## Evidence expectations

Each study has a scope, method, validation, finding, decision, limitation and pinned original artifacts. Review the [evidence index](../../app/research-library/evidence-index.json) and [integrity tests](../../tests/evidence_integrity.test.mjs). The [architecture guide](architecture.md) separates active code, archived evidence and historical branch implementations.

A useful interview discussion is not just what improved; it is why the more complex purchasing policy was rejected, how reproducibility was checked, and what further evidence would be needed before production adoption.
