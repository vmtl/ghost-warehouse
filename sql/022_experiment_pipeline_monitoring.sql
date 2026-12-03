-- Historical pipeline checkpoints, not GitHub job telemetry.
CREATE VIEW reporting.experiment_pipeline_checkpoints AS
WITH d AS (
 SELECT operating_date,completed_at,new_orders,shipped_orders,shipped_units,units_received,purchase_orders_created,
 lag(completed_at) OVER(ORDER BY operating_date) AS prior_completion
 FROM ghost.daily_operations
), audit AS (
 SELECT operating_date,count(*) AS checks,count(*) FILTER(WHERE status='PASS') AS passed,
 count(*) FILTER(WHERE status='FAIL') AS failed,count(*) FILTER(WHERE status NOT IN ('PASS','FAIL')) AS not_evaluated
 FROM reporting.experiment_audit GROUP BY operating_date
)
SELECT d.operating_date,d.completed_at,
 extract(epoch FROM d.completed_at-d.prior_completion) AS checkpoint_gap_seconds,
 d.new_orders,d.shipped_orders,d.shipped_units,d.units_received,d.purchase_orders_created,
 coalesce(a.checks,0) AS checks,coalesce(a.passed,0) AS passed,coalesce(a.failed,0) AS failed,coalesce(a.not_evaluated,0) AS not_evaluated
FROM d LEFT JOIN audit a USING(operating_date);
GRANT SELECT ON reporting.experiment_pipeline_checkpoints TO ghost_web_app;
