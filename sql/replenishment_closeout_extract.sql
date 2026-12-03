-- Read-only closeout extract. Include inherited checkpoint for reconciliation.
-- Static product costs and carrying-cost rate are modeled, not actual expenses.
WITH daily_delta AS (
 SELECT m.product_id,(m.occurred_at AT TIME ZONE 'America/Chicago')::date AS day,
 sum(m.quantity*((m.to_location_id IS NOT NULL)::int-(m.from_location_id IS NOT NULL)::int)) AS units
 FROM ghost.inventory_movements m GROUP BY 1,2
), stock AS (
 SELECT d.operating_date,x.product_id,sum(x.units) AS units
 FROM ghost.daily_operations d JOIN daily_delta x ON x.day<=d.operating_date
 WHERE d.operating_date>=date '2025-12-30' GROUP BY 1,2
), stock_summary AS (
 SELECT s.operating_date,sum(s.units) AS reconstructed_units,
 count(*) FILTER(WHERE s.units>0 AND p.active) AS stocked_active_skus,
 count(*) FILTER(WHERE s.units<0) AS negative_skus,
 sum(s.units*p.unit_cost) AS inventory_value
 FROM stock s JOIN ghost.products p USING(product_id) GROUP BY 1
), open_commitments AS (
 SELECT d.operating_date,sum(l.quantity) AS backlog_units,sum(l.quantity*l.unit_price) AS backlog_value
 FROM ghost.daily_operations d JOIN ghost.orders o ON (o.placed_at AT TIME ZONE 'America/Chicago')::date<=d.operating_date
 JOIN ghost.order_lines l USING(order_id)
 WHERE d.operating_date>=date '2025-12-30'
 AND NOT EXISTS (SELECT 1 FROM ghost.fulfillment_events e WHERE e.order_id=o.order_id AND e.event_type='SHIPPED' AND (e.occurred_at AT TIME ZONE 'America/Chicago')::date<=d.operating_date)
 GROUP BY 1
)
SELECT e.operating_date,e.demand_fingerprint,e.new_orders,e.shipped_orders,e.shipped_units,e.closing_backlog,e.closing_inventory,
 e.units_received,e.units_deferred_receiving,e.purchase_orders_created,e.units_ordered,e.purchase_value,e.revenue,e.modeled_operating_income,
 (SELECT count(*) FROM ghost.products WHERE active)-s.stocked_active_skus AS zero_stock_active_skus,
 s.inventory_value,round(s.inventory_value*a.carrying_annual_pct/36500,2) AS modeled_daily_carrying_cost,
 coalesce(b.backlog_units,0) AS backlog_units,coalesce(b.backlog_value,0) AS backlog_value,
 (s.reconstructed_units=e.closing_inventory AND s.negative_skus=0) AS inventory_reconciled
 FROM reporting.experiment_daily e JOIN stock_summary s USING(operating_date)
 LEFT JOIN open_commitments b USING(operating_date) CROSS JOIN ghost.financial_assumptions a
 WHERE e.operating_date>=date '2025-12-30' AND a.singleton ORDER BY e.operating_date;
