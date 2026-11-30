CREATE TABLE IF NOT EXISTS ghost.pipeline_runs (
 run_id text NOT NULL,
 attempt integer NOT NULL CHECK (attempt > 0),
 stage text NOT NULL CHECK (stage IN ('tests','operations','business_reviews','artifact_publication')),
 started_at timestamptz NOT NULL DEFAULT now(),
 finished_at timestamptz,
 status text NOT NULL DEFAULT 'RUNNING' CHECK (status IN ('RUNNING','SUCCESS','FAILURE','CANCELLED','SKIPPED')),
 PRIMARY KEY(run_id,attempt,stage),
 CHECK (finished_at IS NULL OR finished_at >= started_at),
 CHECK ((status='RUNNING') = (finished_at IS NULL))
);
CREATE OR REPLACE VIEW reporting.pipeline_execution AS
SELECT run_id,attempt,stage,started_at,finished_at,status,
 extract(epoch FROM finished_at-started_at) AS duration_seconds
FROM ghost.pipeline_runs;
GRANT SELECT ON reporting.pipeline_execution TO ghost_web_app,ghost_web_reader;
