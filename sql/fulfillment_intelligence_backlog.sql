-- Additive reporting views; no operational data changes.
BEGIN;
CREATE VIEW reporting.fulfillment_daily AS SELECT operating_date,opening_backlog,new_orders,shipped_orders,closing_backlog,closing_backlog-opening_backlog AS net_backlog_growth,round(100.0*shipped_orders/nullif(new_orders,0),2) AS shipment_demand_pct FROM reporting.daily;

CREATE VIEW reporting.fulfillment_backlog AS WITH a AS (SELECT max(operating_date) AS as_of_date FROM reporting.daily), b AS (SELECT a.as_of_date, ((a.as_of_date+1)::timestamp AT TIME ZONE 'America/Chicago') AS cutoff FROM a), ages AS (SELECT extract(epoch FROM (b.cutoff-o.placed_at))/3600 AS age_hours FROM ghost.orders o CROSS JOIN b WHERE o.status='BACKORDER' AND o.placed_at<b.cutoff) SELECT b.as_of_date,count(ages.age_hours) AS outstanding_orders,round(avg(ages.age_hours),2) AS avg_age_hours,count(*) FILTER (WHERE age_hours<24) AS age_under_24h,count(*) FILTER (WHERE age_hours>=24 AND age_hours<72) AS age_24_to_72h,count(*) FILTER (WHERE age_hours>=72) AS age_72h_plus FROM b LEFT JOIN ages ON true GROUP BY b.as_of_date;

GRANT SELECT ON reporting.fulfillment_daily, reporting.fulfillment_backlog TO ghost_web_reader, ghost_web_app;
COMMIT;
