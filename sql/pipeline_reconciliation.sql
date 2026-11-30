ALTER TABLE ghost.pipeline_runs ADD COLUMN IF NOT EXISTS timing_known boolean NOT NULL DEFAULT true;
CREATE OR REPLACE VIEW reporting.pipeline_execution AS
SELECT run_id,attempt,stage,started_at,finished_at,status,
 CASE WHEN timing_known AND status <> 'SKIPPED' THEN extract(epoch FROM finished_at-started_at) END AS duration_seconds,
 timing_known
FROM ghost.pipeline_runs;
