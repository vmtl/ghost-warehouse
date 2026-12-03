# Unified portfolio reporting

The feature branch consolidates the existing application without changing production or creating a Neon branch.

| Module | Source | Date scope |
|---|---|---|
| Operations / Receiving | Dimensional warehouse lab, ghost reporting views | 26 completed days through 2025-12-30 |
| Data engineering / Predictive analytics | Same lab, analytics views | Analytical watermark and fixed December holdout |
| ICQA | data/portfolio/icqa-integration.json | One-day integration test, 2025-12-01 |
| Receiving comparison / Pipeline evidence | data/portfolio/receiving-experiment.json | Final matched December 2025 replay |
| Research archive | Versioned evidence links on main | Study-specific dates |
| Original operational dashboard | Existing reporting connection, unchanged | Source-specific legacy reporting |

Migration sql/042_consolidated_operations_reporting.sql is installed only in the dimensional lab. The existing analytics pool enforces the intended host, database, role and TLS. Operational reporting runs in repeatable-read read-only transactions. No credentials are committed. The archived readers require no experiment or ICQA database connections. ICQA has 25 planned assignments and no physical count observations; accuracy is null, not zero or perfect. The receiving archive contains 26 matching daily demand fingerprints, 608 passing reconciliations per arm, storage results and checkpoint times. Frozen checkpoint evidence is not live workflow status.

Retirement gate: confirm latest preview build and smoke-test the operations, receiving, ICQA, data engineering, predictive analytics, receiving comparison, pipeline monitoring and research archive routes, including their APIs. Check remaining preview deployments and workflow dependencies before deleting any database. Do not delete the ICQA branch or modify production as part of this migration without the applicable retirement authorization. Archived metrics and fingerprints are not full restorable backups.
