-- ICQA dashboard metrics. Apply after sql/011_icqa_cycle_counts.sql.
CREATE OR REPLACE VIEW ghost.icqa_daily_metrics AS
SELECT operating_date,
       count(*)::bigint AS counts_planned,
       count(*) FILTER (WHERE counted_quantity IS NOT NULL)::bigint AS counts_completed,
       count(*) FILTER (WHERE status='PASS')::bigint AS counts_passed,
       count(*) FILTER (WHERE status='INVESTIGATE')::bigint AS investigations_opened_unresolved,
       count(*) FILTER (WHERE status='RESOLVED')::bigint AS investigations_resolved,
       count(*) FILTER (WHERE counted_quantity < system_quantity)::bigint AS shortage_locations,
       count(*) FILTER (WHERE counted_quantity > system_quantity)::bigint AS overage_locations,
       coalesce(sum(greatest(system_quantity - counted_quantity, 0)),0)::bigint AS shortage_units,
       coalesce(sum(greatest(counted_quantity - system_quantity, 0)),0)::bigint AS overage_units,
       round(100.0 * count(*) FILTER (WHERE counted_quantity = system_quantity)
         / nullif(count(*) FILTER (WHERE counted_quantity IS NOT NULL),0),2)
         AS count_accuracy_pct
FROM ghost.icqa_cycle_counts
GROUP BY operating_date;

CREATE OR REPLACE VIEW ghost.icqa_open_investigations AS
SELECT cycle_count_id, operating_date, product_id, location_id,
       system_quantity, counted_quantity, variance, counted_at,
       investigation_notes, root_cause
FROM ghost.icqa_cycle_counts
WHERE status='INVESTIGATE';

CREATE OR REPLACE VIEW ghost.icqa_dashboard_summary AS
SELECT count(*)::bigint AS total_assignments,
       count(*) FILTER (WHERE counted_quantity IS NOT NULL)::bigint AS completed_counts,
       count(*) FILTER (WHERE status='PLANNED')::bigint AS pending_counts,
       count(*) FILTER (WHERE status='INVESTIGATE')::bigint AS open_investigations,
       count(*) FILTER (WHERE status='RESOLVED')::bigint AS resolved_investigations,
       round(100.0 * count(*) FILTER (WHERE counted_quantity = system_quantity)
         / nullif(count(*) FILTER (WHERE counted_quantity IS NOT NULL),0),2)
         AS inventory_count_accuracy_pct
FROM ghost.icqa_cycle_counts;
