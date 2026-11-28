CREATE SCHEMA IF NOT EXISTS reporting;
CREATE OR REPLACE VIEW reporting.daily AS SELECT operating_date, opening_inventory, opening_backlog, new_orders, shipped_orders, shipped_units, closing_backlog, closing_inventory, units_received, units_deferred_receiving, purchase_orders_created, units_ordered, purchase_value, suppliers_deferred FROM ghost.daily_operations;
CREATE OR REPLACE VIEW reporting.inventory AS WITH balances AS (SELECT product_id, sum(on_hand) AS units FROM ghost.inventory_balance GROUP BY product_id) SELECT count(*) AS products, count(*) FILTER (WHERE coalesce(b.units,0)<=0) AS out_of_stock, coalesce(sum(b.units),0) AS units, coalesce(sum(b.units*p.unit_cost),0) AS inventory_cost FROM ghost.products p LEFT JOIN balances b USING(product_id);
CREATE OR REPLACE VIEW reporting.fulfillment AS SELECT status, coalesce(pending_reason,'UNSPECIFIED') AS pending_reason, count(*) AS orders FROM ghost.orders GROUP BY status,pending_reason;
CREATE OR REPLACE VIEW reporting.procurement AS SELECT p.status,count(DISTINCT p.purchase_order_id) AS purchase_orders,sum(l.quantity_ordered) AS units_ordered,sum(l.quantity_received) AS units_received,sum(l.quantity_outstanding) AS units_outstanding,sum(l.quantity_ordered*l.unit_cost) AS ordered_value FROM ghost.purchase_orders p JOIN ghost.purchase_line_balance l USING(purchase_order_id) GROUP BY p.status;
CREATE OR REPLACE VIEW reporting.workforce AS SELECT department,shift,count(*) AS employees FROM ghost.employees GROUP BY department,shift;
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='ghost_web_reader') THEN CREATE ROLE ghost_web_reader NOLOGIN; END IF; END $$;
GRANT USAGE ON SCHEMA reporting TO ghost_web_reader;
GRANT SELECT ON ALL TABLES IN SCHEMA reporting TO ghost_web_reader;
