-- USD shipment revenue and estimated current-cost margin; backlog is not recognized revenue.
CREATE OR REPLACE VIEW reporting.financial_product AS
WITH sales AS (
 SELECT l.product_id,
 sum(l.quantity) FILTER (WHERE o.status='SHIPPED') AS shipped_units,
 sum(l.quantity*l.unit_price) FILTER (WHERE o.status='SHIPPED') AS shipment_revenue,
 sum(l.quantity*l.unit_price) FILTER (WHERE o.status='BACKORDER') AS backlog_sales_value
 FROM ghost.order_lines l JOIN ghost.orders o USING(order_id) WHERE o.currency='USD' GROUP BY 1
), stock AS (SELECT product_id,sum(on_hand) AS units FROM ghost.inventory_balance GROUP BY 1)
SELECT p.sku,p.product_name,c.name AS category,p.active,p.unit_cost,
 coalesce(s.shipped_units,0) AS shipped_units,coalesce(s.shipment_revenue,0) AS shipment_revenue,
 coalesce(s.shipped_units,0)*p.unit_cost AS estimated_cogs,
 coalesce(s.shipment_revenue,0)-coalesce(s.shipped_units,0)*p.unit_cost AS estimated_gross_profit,
 coalesce(s.backlog_sales_value,0) AS backlog_sales_value,
 coalesce(i.units,0) AS on_hand_units,coalesce(i.units,0)*p.unit_cost AS inventory_value
FROM ghost.products p LEFT JOIN ghost.categories c USING(category_id) LEFT JOIN sales s USING(product_id) LEFT JOIN stock i USING(product_id);
CREATE OR REPLACE VIEW reporting.financial_category AS
SELECT category,count(*) AS sku_count,sum(shipped_units) AS shipped_units,sum(shipment_revenue) AS shipment_revenue,sum(estimated_cogs) AS estimated_cogs,sum(estimated_gross_profit) AS estimated_gross_profit,100*sum(estimated_gross_profit)/nullif(sum(shipment_revenue),0) AS gross_margin_pct,sum(backlog_sales_value) AS backlog_sales_value,sum(inventory_value) AS inventory_value
FROM reporting.financial_product GROUP BY category;
GRANT SELECT ON reporting.financial_product,reporting.financial_category TO ghost_web_app,ghost_web_reader;