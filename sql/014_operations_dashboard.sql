-- Ghost Warehouse operations dashboard: simulated throughput and backlog.
-- Picking productivity views are defined in sql/013_pick_productivity.sql.
CREATE OR REPLACE VIEW ghost.operations_dashboard_daily AS
SELECT d.operating_date,
       d.new_orders,
       d.shipped_orders,
       d.shipped_units,
       d.opening_backlog,
       d.closing_backlog,
       d.opening_inventory,
       d.closing_inventory,
       d.units_received,
       d.units_deferred_receiving,
       round(100.0 * d.shipped_orders /
         nullif(d.new_orders + d.opening_backlog,0),2) AS available_order_clearance_pct,
       p.active_pickers,
       p.completed_pick_tasks,
       p.estimated_pick_minutes,
       p.estimated_route_ft,
       p.tasks_per_estimated_pick_hour
FROM ghost.daily_operations d
LEFT JOIN ghost.pick_productivity_summary p
  ON p.operating_date = d.operating_date;

CREATE OR REPLACE VIEW ghost.operations_dashboard_summary AS
SELECT count(*)::bigint AS operating_days,
       coalesce(sum(new_orders),0)::bigint AS total_new_orders,
       coalesce(sum(shipped_orders),0)::bigint AS total_shipped_orders,
       coalesce(sum(shipped_units),0)::bigint AS total_shipped_units,
       (SELECT closing_backlog FROM ghost.daily_operations
        ORDER BY operating_date DESC LIMIT 1) AS latest_closing_backlog,
       (SELECT closing_inventory FROM ghost.daily_operations
        ORDER BY operating_date DESC LIMIT 1) AS latest_closing_inventory,
       coalesce(sum(units_received),0)::bigint AS total_received_units,
       coalesce(sum(units_deferred_receiving),0)::bigint AS total_deferred_receiving_units
FROM ghost.daily_operations;
