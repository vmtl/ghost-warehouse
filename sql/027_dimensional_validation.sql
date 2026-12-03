-- Reconcile each analytical fact to the authoritative source, independently by grain.
CREATE VIEW analytics.load_validation AS
WITH checks AS (
 SELECT 'order_lines' AS rule,(SELECT count(*) FROM analytics.fact_order_line)=(SELECT count(*) FROM ghost.order_lines) AND (SELECT sum(ordered_value) FROM analytics.fact_order_line)=(SELECT sum(quantity*unit_price) FROM ghost.order_lines) AS ok
 UNION ALL SELECT 'shipment_lines',(SELECT count(*) FROM analytics.fact_shipment_line)=(SELECT count(*) FROM ghost.order_lines l JOIN ghost.orders o USING(order_id) WHERE o.status='SHIPPED')
 UNION ALL SELECT 'shipment_daily_financials',NOT EXISTS(SELECT 1 FROM reporting.financial_pnl_daily p FULL JOIN (SELECT shipment_date_key,sum(quantity) units,sum(revenue) revenue,sum(modeled_cogs) cogs FROM analytics.fact_shipment_line GROUP BY 1) s ON p.operating_date=s.shipment_date_key WHERE p.operating_date IS NULL OR p.revenue IS DISTINCT FROM coalesce(s.revenue,0) OR p.cogs IS DISTINCT FROM coalesce(s.cogs,0))
 UNION ALL SELECT 'inventory_movement_rows',(SELECT count(*) FROM analytics.fact_inventory_movement)=(SELECT count(*) FROM ghost.inventory_movements)
 UNION ALL SELECT 'inventory_balance_by_location',NOT EXISTS(SELECT 1 FROM (SELECT product_key,location_key,sum(delta) qty FROM (SELECT product_key,to_location_key location_key,quantity::bigint delta FROM analytics.fact_inventory_movement WHERE to_location_key IS NOT NULL UNION ALL SELECT product_key,from_location_key,-quantity::bigint FROM analytics.fact_inventory_movement WHERE from_location_key IS NOT NULL) x GROUP BY 1,2) a FULL JOIN ghost.inventory_balance b ON a.product_key=b.product_id AND a.location_key=b.location_id WHERE coalesce(a.qty,0)<>coalesce(b.on_hand,0))
 UNION ALL SELECT 'purchase_lines',(SELECT count(*) FROM analytics.fact_purchase_line)=(SELECT count(*) FROM ghost.purchase_order_lines) AND (SELECT sum(committed_value) FROM analytics.fact_purchase_line)=(SELECT sum(quantity_ordered*unit_cost) FROM ghost.purchase_order_lines)
 UNION ALL SELECT 'receipt_lines',(SELECT count(*) FROM analytics.fact_receipt)=(SELECT count(*) FROM ghost.inbound_receipts) AND (SELECT sum(quantity_received) FROM analytics.fact_receipt)=(SELECT sum(quantity_received) FROM ghost.inbound_receipts)
 UNION ALL SELECT 'pick_tasks',(SELECT count(*) FROM analytics.fact_pick_task)=(SELECT count(*) FROM ghost.pick_tasks WHERE task_status='COMPLETED') AND (SELECT sum(estimated_pick_minutes) FROM analytics.fact_pick_task)=(SELECT sum(estimated_pick_minutes) FROM ghost.pick_tasks WHERE task_status='COMPLETED')
 UNION ALL SELECT 'daily_operations',NOT EXISTS(SELECT 1 FROM analytics.fact_daily_operations a FULL JOIN ghost.daily_operations d ON a.date_key=d.operating_date WHERE a.date_key IS NULL OR d.operating_date IS NULL OR ROW(a.opening_inventory,a.closing_inventory,a.opening_backlog,a.closing_backlog,a.new_orders,a.shipped_orders,a.shipped_units,a.received_units,a.deferred_units,a.purchase_orders,a.ordered_units,a.procurement_commitments) IS DISTINCT FROM ROW(d.opening_inventory,d.closing_inventory,d.opening_backlog,d.closing_backlog,d.new_orders,d.shipped_orders,d.shipped_units,d.units_received,d.units_deferred_receiving,d.purchase_orders_created,d.units_ordered,d.purchase_value))
 UNION ALL SELECT 'product_dimension',(SELECT count(*) FROM analytics.dim_product)=(SELECT count(*) FROM ghost.products)
 UNION ALL SELECT 'location_dimension',(SELECT count(*) FROM analytics.dim_location)=(SELECT count(*) FROM ghost.locations)
 UNION ALL SELECT 'customer_dimension',(SELECT count(*) FROM analytics.dim_customer)=(SELECT count(*) FROM ghost.customers)
 UNION ALL SELECT 'supplier_dimension',(SELECT count(*) FROM analytics.dim_supplier)=(SELECT count(*) FROM ghost.suppliers)
 UNION ALL SELECT 'employee_dimension',(SELECT count(*) FROM analytics.dim_employee)=(SELECT count(*) FROM ghost.employees)
)
SELECT rule,CASE WHEN ok IS TRUE THEN 'PASS' ELSE 'FAIL' END status FROM checks;
CREATE VIEW analytics.sales_by_category_daily AS
SELECT s.shipment_date_key,p.category_name,count(*) shipped_lines,sum(s.quantity) shipped_units,sum(s.revenue) revenue,sum(s.modeled_cogs) modeled_cogs,sum(s.revenue-s.modeled_cogs) modeled_gross_profit
FROM analytics.fact_shipment_line s JOIN analytics.dim_product p USING(product_key) GROUP BY 1,2;
CREATE VIEW analytics.receiving_by_supplier_daily AS
SELECT r.receipt_date_key,s.supplier_code,s.supplier_name,count(*) receipt_rows,sum(r.quantity_received) received_units,sum(r.quantity_received*p.unit_cost) received_purchase_value
FROM analytics.fact_receipt r JOIN analytics.dim_supplier s USING(supplier_key) JOIN analytics.fact_purchase_line p USING(purchase_line_key) GROUP BY 1,2,3;
