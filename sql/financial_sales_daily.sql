-- Shipment-date revenue proxy; current catalog cost is estimated COGS, not historical accounting cost.
CREATE OR REPLACE VIEW reporting.financial_sales_daily AS
WITH shipments AS (
 SELECT order_id,min(occurred_at) AS shipped_at FROM ghost.fulfillment_events WHERE event_type='SHIPPED' GROUP BY order_id
)
SELECT (s.shipped_at AT TIME ZONE 'America/Chicago')::date AS operating_date,
 count(DISTINCT o.order_id) AS shipped_orders,sum(l.quantity) AS shipped_units,
 sum(l.quantity*l.unit_price) AS shipment_revenue,
 sum(l.quantity*p.unit_cost) AS estimated_cogs,
 sum(l.quantity*(l.unit_price-p.unit_cost)) AS estimated_gross_profit
FROM shipments s JOIN ghost.orders o USING(order_id) JOIN ghost.order_lines l USING(order_id) JOIN ghost.products p USING(product_id)
WHERE o.status='SHIPPED' AND o.currency='USD'
GROUP BY 1;
GRANT SELECT ON reporting.financial_sales_daily TO ghost_web_app,ghost_web_reader;