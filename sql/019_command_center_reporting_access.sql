-- Apply to isolated Command Center reporting database only.
-- No warehouse table write privileges are granted.
GRANT USAGE ON SCHEMA ghost TO ghost_web_app;
GRANT SELECT ON ghost.operations_dashboard_summary, ghost.operations_dashboard_daily, ghost.icqa_dashboard_summary, ghost.icqa_daily_metrics, ghost.icqa_open_investigations, ghost.receiving_dashboard_summary, ghost.receiving_daily_metrics, ghost.receiving_po_status TO ghost_web_app;
