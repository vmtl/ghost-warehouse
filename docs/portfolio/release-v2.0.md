# Ghost Warehouse v2.0 — Portfolio Edition

**Status: release candidate; not a published production release.** Track [PR #9](https://github.com/vmtl/ghost-warehouse/pull/9).

## Added

- Unified Warehouse Command Center and consistent cross-workspace navigation.
- Historical operations comparisons, daily exploration and CSV exports.
- Data Engineering Explorer with selected operational and analytical schemas, lineage, quality rules and pinned SQL/Python examples.
- Pipeline Control Center with replay checkpoints, deterministic fingerprints, SQL component benchmarks and accelerated integration evidence.
- Dedicated receiving, ICQA, financial and predictive research workspaces.
- Research Evidence Library with eight studies and 30 source references.
- Responsive layout refinements and scroll-collapsing brand masthead with reduced-motion handling.
- Cross-workspace integrity tests, browser acceptance and role-specific repository review documentation.

## Evidence and validation

The evidence audit compared 954 selected values across 106 scenario-day records to original experiment archives. The archived studies retain their limitations; no model leaderboard, physical count accuracy, end-to-end acceleration or full-year materialization is invented.

At commit `a0cdb10497c758216b8618c8d09822e9447f3c69`, regression, fulfillment and web workflows succeeded; 32 analytical tests, 44 viewport layout assertions and runtime/interaction acceptance passed. At masthead checkpoint `22a42af5609ee7bcbf337b7f3e11d5a1e235fe02`, regression, fulfillment, analytical tests and Next.js build passed; final browser status must be checked against the latest release head. [Previous passed web workflow](https://github.com/vmtl/ghost-warehouse/actions/runs/47369790597) · [Masthead validation](https://github.com/vmtl/ghost-warehouse/actions/runs/47370707123).

## Release gates

- All required checks green for the exact final candidate revision, including masthead geometry and interaction checks.
- Review current generated screenshots and resolve any regressions.
- Confirm Vercel access and deployment allowance; review duplicate-project configuration separately.
- Re-enable development-branch preview deployment only when appropriate.
- Validate a preview for static routes, navigation, exports and runtime errors.
- Merge after acceptance, deploy production, verify unauthenticated access and public URL.
- Publish the release tag and final notes only after production verification.

The separate live database application remains intact. No Neon migration or paid upgrade is part of this release candidate. The label v2.0 is the portfolio release designation; the package version remains unchanged until release.
