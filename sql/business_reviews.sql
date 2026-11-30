-- Completed operating days only; partial periods are not full-period forecasts.
CREATE OR REPLACE VIEW reporting.business_reviews AS
WITH periods AS (
 SELECT p.grain,date_trunc(p.grain,d.operating_date::timestamp)::date AS period_start,d.*
 FROM reporting.daily d CROSS JOIN (VALUES ('day'),('week'),('month')) p(grain)
)
SELECT grain,period_start,min(operating_date) first_operating_day,max(operating_date) last_operating_day,count(*) operating_days,
(array_agg(opening_inventory ORDER BY operating_date))[1] opening_inventory,
(array_agg(closing_inventory ORDER BY operating_date DESC))[1] closing_inventory,
(array_agg(opening_backlog ORDER BY operating_date))[1] opening_backlog,
(array_agg(closing_backlog ORDER BY operating_date DESC))[1] closing_backlog,
sum(new_orders) new_orders,sum(shipped_orders) shipped_orders,sum(shipped_units) shipped_units,sum(units_received) units_received,sum(purchase_value) purchase_value,
round(100.0*sum(shipped_orders)/nullif(sum(new_orders),0),2) shipment_to_demand_pct,
sum(new_orders)-sum(shipped_orders) net_backlog_growth
FROM periods GROUP BY grain,period_start;
GRANT SELECT ON reporting.business_reviews TO ghost_web_app, ghost_web_reader;
