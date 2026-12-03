# Predictive replenishment experiment (not yet enabled)

## Design
Fork two labs from the completed optimized December 30, 2025 checkpoint. Both use optimized receiving, identical source data, seasonal-v1 demand seed 20251201, and the same Python engine. Static retains existing replenishment; predictive uses the trailing 14 operating days of ordered demand (including the current operating day after fulfillment), 1.645 standard deviations of lead-time demand, and supplier calendar lead times mapped to operating days. It orders to the proposed reorder point when inventory position is below that point. This changes both trigger and order-up-to logic. Supplier minimums still apply.

## Window
December 31, 2025 through January 30, 2026 (27 operating days, excluding Sundays). The first seven operating days provide an integration smoke test but are not enough to observe all supplier lead times. Preserve historical dates and the initial fingerprints. Advance in batches of up to seven operating days; never rerun the December history as a new experiment.

## Measurements
Compare only matched, audited dates and demand fingerprints. Report orders and units shipped, new demand, closing backlog, closing zero-stock SKU count, receipts, cumulative receiving deferrals (not unique units), procurement commitments, ending inventory value and modeled operating-day carrying expense. Compare throughput relative to procurement and working capital, not assumed causal service-level benefits. Report backlog order value separately from lost revenue; no simulated expenses are actual accounting results.

## Provisioning gate
Static Neon branch br-plain-rice-be1hjnxn was cloned and 12/12 normalized business fingerprints match the completed optimized December scenario. Predictive clone failed because of the Neon branch limit. Do not run either arm until the second clone is independently verified. Do not delete or repurpose existing branches without approval.

Then set the exact predictive endpoint in scripts/replay_replenishment.py, install sql/041_replenishment_experiment_config.sql only on the two verified experiment branches and insert their respective policy markers. Confirm runner privileges and opening data; configure the branch-restricted GitHub environment predictive-replenishment with the two historical_runner database secrets. Register the workflow on the default branch only with approval. Run a seven-day pilot on each arm before continuing. No production promotion is part of this study.

## Limitations
The policy includes all outstanding supply in inventory position, even if overdue, while reporting timely supply separately. It does not optimize purchasing budgets or guarantee a 95% service level. Demand is simulated and the 14-day history is short. The full period is an exploratory forward policy evaluation, not evidence of real-world effectiveness.
