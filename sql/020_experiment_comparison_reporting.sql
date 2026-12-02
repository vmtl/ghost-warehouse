-- Isolated experimental reporting only. No base-table access granted.
CREATE VIEW reporting.experiment_daily AS
WITH demand AS (
 SELECT (o.placed_at AT TIME ZONE 'America/Chicago')::date AS day,
 md5(string_agg(md5(jsonb_build_array(o.order_number,o.customer_id,o.placed_at AT TIME ZONE 'UTC',o.channel,o.currency,l.source_line_code,l.product_id,l.quantity,l.unit_price)::text),'' ORDER BY o.order_number,l.source_line_code)) AS demand_fingerprint
 FROM ghost.orders o JOIN ghost.order_lines l USING(order_id) GROUP BY 1
), picks AS (
 SELECT (e.occurred_at AT TIME ZONE 'America/Chicago')::date AS day,
 sum(t.estimated_pick_minutes) AS pick_minutes, sum(t.estimated_route_ft) AS route_ft, count(*) AS pick_tasks
 FROM ghost.pick_tasks t JOIN ghost.fulfillment_events e USING(order_id)
 WHERE e.event_type='SHIPPED' AND t.task_status='COMPLETED' GROUP BY 1
)
SELECT d.operating_date,d.new_orders,d.shipped_orders,d.shipped_units,d.closing_backlog,d.closing_inventory,
 d.units_received,d.units_deferred_receiving,d.purchase_orders_created,d.units_ordered,d.purchase_value,
 f.revenue,f.modeled_operating_income,coalesce(p.pick_minutes,0) AS pick_minutes,
 coalesce(p.route_ft,0) AS route_ft,coalesce(p.pick_tasks,0) AS pick_tasks,a.demand_fingerprint
FROM ghost.daily_operations d LEFT JOIN reporting.financial_pnl_daily f USING(operating_date)
LEFT JOIN demand a ON a.day=d.operating_date LEFT JOIN picks p ON p.day=d.operating_date;
CREATE VIEW reporting.experiment_audit AS
SELECT operating_date,check_name,status FROM (-- Independent read-only historical audit. Zero violations is required;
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
), global_checks AS (
 SELECT 'opening_inventory_ledger' AS check_name,coalesce(sum(quantity),0)=19870 AS ok FROM ghost.inventory_movements WHERE reference_type='INITIAL_RECEIPT'
 UNION ALL SELECT 'no_negative_stock',NOT EXISTS(SELECT 1 FROM ghost.inventory_balance WHERE on_hand<0)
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
 UNION ALL SELECT 'latest_inventory_balance',coalesce((SELECT closing_inventory FROM d ORDER BY operating_date DESC LIMIT 1),19870)=(SELECT coalesce(sum(on_hand),0) FROM ghost.inventory_balance)
 UNION ALL SELECT 'latest_backlog_balance',coalesce((SELECT closing_backlog FROM d ORDER BY operating_date DESC LIMIT 1),0)=(SELECT count(*) FROM ghost.orders WHERE status IN ('NEW','BACKORDER'))
 UNION ALL SELECT 'no_unreported_transaction_dates',NOT EXISTS(
 SELECT day FROM (SELECT day FROM demand UNION SELECT day FROM shipments UNION SELECT day FROM movements UNION SELECT day FROM receipts UNION SELECT day FROM purchasing) x WHERE NOT EXISTS(SELECT 1 FROM d WHERE operating_date=x.day))
)
SELECT operating_date,check_name,CASE WHEN ok IS TRUE THEN 'PASS' ELSE 'FAIL' END AS status FROM checks
UNION ALL SELECT NULL::date,check_name,CASE WHEN ok IS TRUE THEN 'PASS' ELSE 'FAIL' END FROM global_checks
UNION ALL SELECT NULL::date,'historical_days_present',CASE WHEN EXISTS(SELECT 1 FROM d) THEN 'PASS' ELSE 'NOT_RUN' END
ORDER BY operating_date NULLS FIRST,check_name) a
UNION ALL SELECT operating_date,check_name,status FROM (-- Compare persisted shipment lines and modeled expenses to reporting views.
WITH shipped AS (
 SELECT (e.occurred_at AT TIME ZONE 'America/Chicago')::date AS day,
 count(DISTINCT o.order_id) AS orders, sum(l.quantity) AS units,
 sum(l.quantity*l.unit_price) AS revenue, sum(l.quantity*p.unit_cost) AS cogs
 FROM ghost.fulfillment_events e JOIN ghost.orders o USING(order_id)
 JOIN ghost.order_lines l USING(order_id) JOIN ghost.products p USING(product_id)
 WHERE e.event_type='SHIPPED' AND o.status='SHIPPED' AND o.currency='USD' GROUP BY 1
), labor AS (
 SELECT sum(hourly_rate_usd*extract(epoch FROM (shift_end-shift_start+CASE WHEN shift_end<shift_start THEN interval '24 hours' ELSE interval '0 hours' END))/3600) AS wages
 FROM ghost.employees WHERE status='ACTIVE'
), facility AS (SELECT sum(square_feet) AS sqft FROM ghost.facilities)
SELECT d.operating_date,v.name AS check_name,CASE WHEN v.ok IS TRUE THEN 'PASS' ELSE 'FAIL' END AS status
FROM ghost.daily_operations d LEFT JOIN shipped s ON s.day=d.operating_date
LEFT JOIN reporting.financial_pnl_daily p USING(operating_date)
LEFT JOIN ghost.financial_assumptions a ON a.singleton
CROSS JOIN labor l CROSS JOIN facility f
CROSS JOIN LATERAL (VALUES
 ('financial_shipped_orders',d.shipped_orders=coalesce(s.orders,0) AND p.shipped_orders=d.shipped_orders),
 ('financial_shipped_units',d.shipped_units=coalesce(s.units,0)),
 ('financial_revenue',p.revenue=coalesce(s.revenue,0)),
 ('financial_cogs',p.cogs=coalesce(s.cogs,0)),
 ('financial_gross_profit',p.gross_profit=coalesce(s.revenue,0)-coalesce(s.cogs,0)),
 ('financial_labor',p.labor_cost=round(l.wages*(1+a.payroll_burden_pct/100),2)),
 ('financial_packaging',p.packaging_cost=d.shipped_orders*a.packaging_per_order),
 ('financial_freight',p.freight_cost=d.shipped_orders*a.freight_per_order),
 ('financial_facility',p.facility_cost=round(f.sqft*a.facility_annual_per_sqft/365,2)),
 ('financial_operating_income',p.modeled_operating_income=coalesce(s.revenue,0)-coalesce(s.cogs,0)-round(l.wages*(1+a.payroll_burden_pct/100),2)-d.shipped_orders*(a.packaging_per_order+a.freight_per_order)-round(f.sqft*a.facility_annual_per_sqft/365,2))
) v(name,ok)
ORDER BY d.operating_date,v.name) f;
GRANT SELECT ON reporting.experiment_daily, reporting.experiment_audit TO ghost_web_app;
