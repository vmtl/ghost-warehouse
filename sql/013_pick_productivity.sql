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
