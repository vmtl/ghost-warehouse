-- Advisory only: no purchase orders or operational writes.
-- Quantity is a 30-operating-day net deficit, not an optimized order size.
CREATE OR REPLACE VIEW reporting.inventory_replenishment_advisory AS
SELECT sku, product_name, as_of_date, training_days, on_hand, outstanding,
       daily_demand, first_shortage_day, ending_balance,
       greatest(outstanding-on_hand,0) AS immediate_uncovered_units,
       CASE WHEN training_days >= 7 AND ending_balance IS NOT NULL
            THEN ceil(greatest(-ending_balance,0)) END AS scenario_net_replenishment_units,
       CASE WHEN on_hand < outstanding THEN 'IMMEDIATE_REVIEW'
            WHEN training_days < 7 OR ending_balance IS NULL THEN 'INSUFFICIENT_HISTORY'
            WHEN first_shortage_day IS NOT NULL THEN 'PROJECTED_SHORTAGE_REVIEW'
            ELSE 'MONITOR' END AS action,
       CASE WHEN training_days >= 7 THEN 'UNVALIDATED_SCENARIO'
            ELSE 'INSUFFICIENT_HISTORY' END AS scenario_status
FROM reporting.inventory_risk_scenario;
GRANT SELECT ON reporting.inventory_replenishment_advisory TO ghost_web_reader,ghost_web_app;
