# Operational intelligence v0.3

Read-only reporting views: supplier_orders, supplier_scorecard, employee_activity, integrity_checks, pipeline_history. The supplier scorecard uses completed orders with a recorded final receipt. Employee names are synthetic; modeled pick estimates are not labor productivity measurements. Historical filters apply to the most recent 90 operating dates and not to current-state balances. Data quality checks are computed from committed records and cannot certify GitHub scheduler uptime. No operational transaction or simulation logic was changed.
