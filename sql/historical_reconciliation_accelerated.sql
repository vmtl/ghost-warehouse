-- Independent read-only historical audit. Zero violations is required;
-- an empty history is NOT a successful operating-day validation.
WITH d AS (
 SELECT *, lag(closing_inventory) OVER (ORDER BY operating_date) AS prev_inventory,
 lag(closing_backlog) OVER (ORDER BY operating_date) AS prev_backlog,
 lag(operating_date) OVER (ORDER BY operating_date) AS prev_date
 FROM ghost.daily_operations
), demand AS (
 SELECT (placed_at AT TIME ZONE 'America/Chicago')::date AS day,count(*) AS n
 FROM ghost.orders GROUP BY 1
), shipments AS (
 SELECT (occurred_at AT TIME ZONE 'America/Chicago')::date AS day,count(*) AS n
 FROM ghost.fulfillment_events WHERE event_type='SHIPPED' GROUP BY 1
), movements AS (
 SELECT (occurred_at AT TIME ZONE 'America/Chicago')::date AS day,
 sum(quantity) FILTER (WHERE movement_type='SHIP') AS shipped,
 sum(quantity * ((to_location_id IS NOT NULL)::int-(from_location_id IS NOT NULL)::int)) AS net
 FROM ghost.inventory_movements WHERE reference_type IS DISTINCT FROM 'INITIAL_RECEIPT' GROUP BY 1
), receipts AS (
 SELECT (received_at AT TIME ZONE 'America/Chicago')::date AS day,sum(quantity_received) AS units
 FROM ghost.inbound_receipts GROUP BY 1
), purchasing AS (
 SELECT p.ordered_on AS day,count(DISTINCT p.purchase_order_id) AS n,
 sum(l.quantity_ordered) AS units,sum(l.quantity_ordered*l.unit_cost) AS value
 FROM ghost.purchase_orders p JOIN ghost.purchase_order_lines l USING(purchase_order_id) GROUP BY 1
), checks AS (
 SELECT d.operating_date, v.check_name, v.ok
 FROM d LEFT JOIN demand a ON a.day=d.operating_date
 LEFT JOIN shipments s ON s.day=d.operating_date
 LEFT JOIN movements m ON m.day=d.operating_date
 LEFT JOIN receipts r ON r.day=d.operating_date
 LEFT JOIN purchasing p ON p.day=d.operating_date
 CROSS JOIN LATERAL (VALUES
 ('inventory_equation',closing_inventory=opening_inventory+units_received-shipped_units),
 ('inventory_ledger',closing_inventory=opening_inventory+coalesce(m.net,0)),
 ('backlog_equation',closing_backlog=opening_backlog+new_orders-shipped_orders),
 ('inventory_continuity',opening_inventory=coalesce(prev_inventory,19870)),
 ('backlog_continuity',opening_backlog=coalesce(prev_backlog,0)),
 ('calendar_continuity',operating_date=coalesce(prev_date+CASE WHEN extract(isodow FROM prev_date)=6 THEN 2 ELSE 1 END,date '2025-12-01') AND extract(isodow FROM operating_date)<>7),
 ('order_count',new_orders=coalesce(a.n,0)),
 ('shipment_count',shipped_orders=coalesce(s.n,0)),
 ('shipment_units',shipped_units=coalesce(m.shipped,0)),
 ('receipt_units',units_received=coalesce(r.units,0)),
 ('purchase_count',purchase_orders_created=coalesce(p.n,0)),
 ('purchase_units',units_ordered=coalesce(p.units,0)),
 ('purchase_value',purchase_value=coalesce(p.value,0))
 ) v(check_name,ok)
), balance_totals AS MATERIALIZED (
 -- Both global inventory checks read one complete ledger-derived balance.
 SELECT coalesce(sum(on_hand),0) AS stock,count(*) FILTER (WHERE on_hand<0) AS negatives
 FROM ghost.inventory_balance
), global_checks AS (
 SELECT 'opening_inventory_ledger' AS check_name,coalesce(sum(quantity),0)=19870 AS ok FROM ghost.inventory_movements WHERE reference_type='INITIAL_RECEIPT'
 UNION ALL SELECT 'no_negative_stock',(SELECT negatives=0 FROM balance_totals)
 UNION ALL SELECT 'no_production_pilot',NOT EXISTS(SELECT 1 FROM ghost.pilot_imports)
 UNION ALL SELECT 'receipt_movement_match',NOT EXISTS(
 SELECT 1 FROM ghost.inbound_receipts r LEFT JOIN ghost.inventory_movements m USING(movement_id)
 WHERE m.movement_id IS NULL OR m.product_id IS DISTINCT FROM r.product_id OR m.to_location_id IS DISTINCT FROM r.location_id OR m.quantity IS DISTINCT FROM r.quantity_received)
 UNION ALL SELECT 'no_over_receipt',NOT EXISTS(
 SELECT 1 FROM ghost.purchase_order_lines l JOIN ghost.inbound_receipts r USING(purchase_order_line_id)
 GROUP BY l.purchase_order_line_id,l.quantity_ordered HAVING sum(r.quantity_received)>l.quantity_ordered)
 UNION ALL SELECT 'shipped_line_allocation',NOT EXISTS(
 SELECT 1 FROM ghost.order_lines l JOIN ghost.orders o USING(order_id)
 LEFT JOIN ghost.allocations a ON a.order_line_id=l.order_line_id AND a.reservation_status='FULFILLED'
 WHERE o.status='SHIPPED' GROUP BY l.order_line_id,l.quantity HAVING coalesce(sum(a.quantity_reserved),0)<>l.quantity)
 UNION ALL SELECT 'latest_inventory_balance',coalesce((SELECT closing_inventory FROM d ORDER BY operating_date DESC LIMIT 1),19870)=(SELECT stock FROM balance_totals)
 UNION ALL SELECT 'latest_backlog_balance',coalesce((SELECT closing_backlog FROM d ORDER BY operating_date DESC LIMIT 1),0)=(SELECT count(*) FROM ghost.orders WHERE status IN ('NEW','BACKORDER'))
 UNION ALL SELECT 'no_unreported_transaction_dates',NOT EXISTS(
 SELECT day FROM (SELECT day FROM demand UNION SELECT day FROM shipments UNION SELECT day FROM movements UNION SELECT day FROM receipts UNION SELECT day FROM purchasing) x WHERE NOT EXISTS(SELECT 1 FROM d WHERE operating_date=x.day))
)
SELECT operating_date,check_name,CASE WHEN ok IS TRUE THEN 'PASS' ELSE 'FAIL' END AS status FROM checks
UNION ALL SELECT NULL::date,check_name,CASE WHEN ok IS TRUE THEN 'PASS' ELSE 'FAIL' END FROM global_checks
UNION ALL SELECT NULL::date,'historical_days_present',CASE WHEN EXISTS(SELECT 1 FROM d) THEN 'PASS' ELSE 'NOT_RUN' END
ORDER BY operating_date NULLS FIRST,check_name;
