CREATE TABLE IF NOT EXISTS reporting.pipeline_execution_log (
execution_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
pipeline_id text NOT NULL, external_run_id text NOT NULL, attempt integer NOT NULL DEFAULT 1 CHECK(attempt>0),
started_at timestamptz NOT NULL, finished_at timestamptz,
status text NOT NULL CHECK(status IN ('RUNNING','SUCCESS','FAILED','CANCELLED')),
error_summary text, UNIQUE(pipeline_id,external_run_id,attempt),
CHECK(finished_at IS NULL OR finished_at>=started_at),
CHECK((status='RUNNING')=(finished_at IS NULL)));
CREATE OR REPLACE VIEW reporting.pipeline_execution_metrics AS SELECT pipeline_id,count(*) executions,count(*) FILTER(WHERE status='SUCCESS') successes,count(*) FILTER(WHERE status='FAILED') failures,count(*) FILTER(WHERE status='RUNNING') running,round(avg(extract(epoch FROM finished_at-started_at)) FILTER(WHERE status='SUCCESS'),2) avg_success_seconds,max(finished_at) FILTER(WHERE status='SUCCESS') last_success FROM reporting.pipeline_execution_log GROUP BY pipeline_id;
CREATE OR REPLACE VIEW reporting.pipeline_data_freshness AS SELECT max(operating_date) latest_operating_date,max(completed_at) latest_completion,round(extract(epoch FROM now()-max(completed_at))/3600,2) hours_since_completion,CASE WHEN max(completed_at) IS NULL THEN 'UNKNOWN' WHEN now()-max(completed_at)>interval '48 hours' THEN 'STALE' ELSE 'WITHIN_THRESHOLD' END freshness FROM reporting.pipeline_history;
GRANT SELECT ON reporting.pipeline_execution_metrics,reporting.pipeline_data_freshness TO ghost_web_app,ghost_web_reader;