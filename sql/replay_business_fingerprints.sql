-- Compare complete normalized business-row multisets in UTC; no writes.
WITH records AS (
SELECT 'orders' entity, to_jsonb(o)-'order_id' payload FROM ghost.orders o
UNION ALL SELECT 'order_lines', (to_jsonb(l)-'order_line_id'-'order_id')||jsonb_build_object('order_number',o.order_number) FROM ghost.order_lines l JOIN ghost.orders o USING(order_id)
UNION ALL SELECT 'allocations',(to_jsonb(a)-'order_line_id')||jsonb_build_object('source_line_code',l.source_line_code) FROM ghost.allocations a JOIN ghost.order_lines l USING(order_line_id)
UNION ALL SELECT 'fulfillment_events',(to_jsonb(e)-'order_id')||jsonb_build_object('order_number',o.order_number) FROM ghost.fulfillment_events e JOIN ghost.orders o USING(order_id)
UNION ALL SELECT 'pick_tasks',(to_jsonb(t)-'order_id')||jsonb_build_object('order_number',o.order_number) FROM ghost.pick_tasks t JOIN ghost.orders o USING(order_id)
UNION ALL SELECT 'inventory_movements',to_jsonb(m)-'movement_id' FROM ghost.inventory_movements m
UNION ALL SELECT 'purchase_orders',to_jsonb(p)-'purchase_order_id' FROM ghost.purchase_orders p
UNION ALL SELECT 'purchase_order_lines',(to_jsonb(l)-'purchase_order_line_id'-'purchase_order_id')||jsonb_build_object('po_number',p.po_number) FROM ghost.purchase_order_lines l JOIN ghost.purchase_orders p USING(purchase_order_id)
UNION ALL SELECT 'inbound_receipts',(to_jsonb(r)-'receipt_id'-'purchase_order_line_id'-'movement_id')||jsonb_build_object('po_number',p.po_number,'po_product',l.product_id,'movement',to_jsonb(m)-'movement_id') FROM ghost.inbound_receipts r JOIN ghost.purchase_order_lines l USING(purchase_order_line_id) JOIN ghost.purchase_orders p USING(purchase_order_id) JOIN ghost.inventory_movements m USING(movement_id)
UNION ALL SELECT 'daily_operations',to_jsonb(d)-'completed_at' FROM ghost.daily_operations d
UNION ALL SELECT 'inventory_balance',to_jsonb(b) FROM ghost.inventory_balance b
UNION ALL SELECT 'historical_scenario',to_jsonb(s) FROM ghost.historical_scenario s
), entities(entity) AS (VALUES ('orders'),('order_lines'),('allocations'),('fulfillment_events'),('pick_tasks'),('inventory_movements'),('purchase_orders'),('purchase_order_lines'),('inbound_receipts'),('daily_operations'),('inventory_balance'),('historical_scenario'))
SELECT e.entity,count(r.payload) AS row_count,md5(coalesce(string_agg(md5(r.payload::text),'' ORDER BY md5(r.payload::text)),'')) AS fingerprint FROM entities e LEFT JOIN records r USING(entity) GROUP BY e.entity ORDER BY e.entity;
