-- Append-only forecast vintages; no operational tables modified.
CREATE SCHEMA IF NOT EXISTS predictive;
CREATE TABLE IF NOT EXISTS predictive.forecast_runs (
 run_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 training_cutoff date NOT NULL, model_version text NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now(),
 training_days integer NOT NULL CHECK(training_days>=0),
 UNIQUE(training_cutoff,model_version)
);
CREATE TABLE IF NOT EXISTS predictive.forecast_points (
 run_id bigint NOT NULL REFERENCES predictive.forecast_runs(run_id),
 target_date date NOT NULL, horizon integer NOT NULL CHECK(horizon BETWEEN 1 AND 30),
 metric text NOT NULL CHECK(metric IN ('demand','shipments','backlog','pick_minutes')),
 estimate numeric NOT NULL CHECK(estimate>=0),
 PRIMARY KEY(run_id,target_date,metric)
);
CREATE OR REPLACE VIEW reporting.forecast_evaluation AS
SELECT r.training_cutoff,r.model_version,p.target_date,p.horizon,p.metric,p.estimate,
 CASE p.metric WHEN 'demand' THEN d.new_orders WHEN 'shipments' THEN d.shipped_orders WHEN 'backlog' THEN d.closing_backlog END AS actual
FROM predictive.forecast_runs r JOIN predictive.forecast_points p USING(run_id)
LEFT JOIN ghost.daily_operations d ON d.operating_date=p.target_date
WHERE p.target_date>r.training_cutoff;
GRANT SELECT ON reporting.forecast_evaluation TO ghost_web_reader,ghost_web_app;
