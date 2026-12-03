-- Apply only to dimensional warehouse reporting lab, not production.
-- Labor productivity reporting based on the actual Ghost Warehouse schema.
-- Estimated picking minutes are simulated workload, not measured labor hours.
CREATE OR REPLACE VIEW ghost.pick_productivity_daily AS
SELECT (fe.occurred_at AT TIME ZONE 'America/Chicago')::date AS operating_date,
       pt.employee_id,
       count(DISTINCT pt.pick_task_id)::bigint AS completed_pick_tasks,
       round(sum(pt.estimated_pick_minutes),2) AS estimated_pick_minutes,
       round(sum(pt.estimated_route_ft),2) AS estimated_route_ft,
       round(count(DISTINCT pt.pick_task_id) * 60.0 /
             nullif(sum(pt.estimated_pick_minutes),0),2) AS tasks_per_estimated_pick_hour
FROM ghost.pick_tasks pt
JOIN ghost.fulfillment_events fe
  ON fe.order_id = pt.order_id
 AND fe.event_type = 'PICKED'
 AND fe.employee_id = pt.employee_id
WHERE pt.task_status = 'COMPLETED'
GROUP BY (fe.occurred_at AT TIME ZONE 'America/Chicago')::date, pt.employee_id;

CREATE OR REPLACE VIEW ghost.pick_productivity_summary AS
SELECT operating_date,
       count(DISTINCT employee_id)::bigint AS active_pickers,
       sum(completed_pick_tasks)::bigint AS completed_pick_tasks,
       round(sum(estimated_pick_minutes),2) AS estimated_pick_minutes,
       round(sum(estimated_route_ft),2) AS estimated_route_ft,
       round(sum(completed_pick_tasks) * 60.0 /
             nullif(sum(estimated_pick_minutes),0),2) AS tasks_per_estimated_pick_hour
FROM ghost.pick_productivity_daily
GROUP BY operating_date;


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


CREATE OR REPLACE VIEW ghost.receiving_daily_metrics AS
SELECT (r.received_at AT TIME ZONE 'America/Chicago')::date AS operating_date,
count(*)::bigint AS receipt_lines,
sum(r.quantity_received)::bigint AS units_received,
count(DISTINCT r.location_id)::bigint AS destination_locations,
coalesce(sum(r.quantity_received) FILTER (WHERE (r.received_at AT TIME ZONE 'America/Chicago')::date > po.expected_delivery_on),0)::bigint AS late_received_units
FROM ghost.inbound_receipts r
JOIN ghost.purchase_order_lines l ON l.purchase_order_line_id=r.purchase_order_line_id
JOIN ghost.purchase_orders po ON po.purchase_order_id=l.purchase_order_id
GROUP BY (r.received_at AT TIME ZONE 'America/Chicago')::date;

CREATE OR REPLACE VIEW ghost.receiving_po_status AS
SELECT po.purchase_order_id,po.po_number,po.supplier_id,po.expected_delivery_on,po.status,
sum(l.quantity_ordered)::bigint AS units_ordered,
coalesce(sum(rec.units_received),0)::bigint AS units_received,
greatest(sum(l.quantity_ordered)-coalesce(sum(rec.units_received),0),0)::bigint AS units_outstanding
FROM ghost.purchase_orders po
JOIN ghost.purchase_order_lines l ON l.purchase_order_id=po.purchase_order_id
LEFT JOIN (SELECT purchase_order_line_id,sum(quantity_received)::bigint AS units_received FROM ghost.inbound_receipts GROUP BY purchase_order_line_id) rec
ON rec.purchase_order_line_id=l.purchase_order_line_id
GROUP BY po.purchase_order_id,po.po_number,po.supplier_id,po.expected_delivery_on,po.status;

CREATE OR REPLACE VIEW ghost.receiving_dashboard_summary AS
SELECT (SELECT count(*) FROM ghost.inbound_receipts)::bigint AS receipt_lines,
(SELECT coalesce(sum(quantity_received),0) FROM ghost.inbound_receipts)::bigint AS units_received,
(SELECT count(DISTINCT location_id) FROM ghost.inbound_receipts)::bigint AS destination_locations,
(SELECT coalesce(sum(units_outstanding),0) FROM ghost.receiving_po_status)::bigint AS outstanding_units,
(SELECT count(*) FROM ghost.receiving_po_status WHERE units_outstanding>0 AND expected_delivery_on<CURRENT_DATE)::bigint AS overdue_purchase_orders;

-- Report overdue purchase orders as of the latest completed operating date.
-- An initialized database has no reporting date; overdue count is zero until operations begin.
CREATE OR REPLACE VIEW ghost.receiving_dashboard_summary AS
SELECT ( SELECT count(*) AS count
           FROM ghost.inbound_receipts) AS receipt_lines,
    ( SELECT COALESCE(sum(inbound_receipts.quantity_received), 0::bigint) AS "coalesce"
           FROM ghost.inbound_receipts) AS units_received,
    ( SELECT count(DISTINCT inbound_receipts.location_id) AS count
           FROM ghost.inbound_receipts) AS destination_locations,
    (( SELECT COALESCE(sum(receiving_po_status.units_outstanding), 0::numeric) AS "coalesce"
           FROM ghost.receiving_po_status))::bigint AS outstanding_units,
    ( SELECT count(*) AS count
           FROM ghost.receiving_po_status
          WHERE receiving_po_status.units_outstanding > 0 AND receiving_po_status.expected_delivery_on < (SELECT max(operating_date) FROM ghost.daily_operations)) AS overdue_purchase_orders;

GRANT USAGE ON SCHEMA ghost TO ghost_web_app;
GRANT SELECT ON ghost.operations_dashboard_summary, ghost.operations_dashboard_daily, ghost.receiving_dashboard_summary, ghost.receiving_daily_metrics, ghost.receiving_po_status TO ghost_web_app;
