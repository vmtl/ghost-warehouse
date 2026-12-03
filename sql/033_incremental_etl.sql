-- Static-master, append-only historical source; fail closed on reconciliation drift.
CREATE FUNCTION analytics.refresh_incremental() RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE lo date; hi date; run_key bigint; counts jsonb; n bigint; err text;
BEGIN
 PERFORM pg_advisory_xact_lock(612008);
 SELECT through_date INTO STRICT lo FROM analytics.etl_watermark WHERE pipeline_name='dimensional_daily' FOR UPDATE;
 SELECT max(operating_date) INTO hi FROM ghost.daily_operations;
 INSERT INTO analytics.etl_execution(pipeline_name,status,from_exclusive,through_date) VALUES('dimensional_daily','RUNNING',lo,hi) RETURNING execution_id INTO run_key;
 BEGIN
 IF hi IS NULL OR hi<lo THEN RAISE EXCEPTION 'Source checkpoint regressed'; END IF;
 IF EXISTS(SELECT 1 FROM ghost.pilot_imports) OR NOT EXISTS(SELECT 1 FROM ghost.historical_scenario WHERE opening_date=date '2025-12-01' AND seed=20251201 AND profile='seasonal-v1') THEN RAISE EXCEPTION 'Unexpected source'; END IF;
 IF EXISTS(SELECT 1 FROM (SELECT operating_date,lag(operating_date) OVER(ORDER BY operating_date) prev FROM ghost.daily_operations) d WHERE operating_date<>coalesce(prev+CASE WHEN extract(isodow FROM prev)=6 THEN 2 ELSE 1 END,date '2025-12-01') OR extract(isodow FROM operating_date)=7) THEN RAISE EXCEPTION 'Noncontiguous source'; END IF;
 IF EXISTS(SELECT 1 FROM ghost.orders WHERE currency<>'USD') OR EXISTS(SELECT 1 FROM ghost.purchase_orders WHERE currency<>'USD') THEN RAISE EXCEPTION 'Unsupported currency'; END IF;
 IF EXISTS(SELECT order_id FROM ghost.fulfillment_events WHERE event_type='SHIPPED' GROUP BY order_id HAVING count(*)<>1) THEN RAISE EXCEPTION 'Duplicate shipment event'; END IF;
 counts='{}'::jsonb;
 INSERT INTO analytics.fact_order_line SELECT l.order_line_id,o.order_number,l.source_line_code,(o.placed_at AT TIME ZONE 'America/Chicago')::date,l.product_id,o.customer_id,l.quantity,l.unit_price,l.quantity*l.unit_price,o.currency FROM ghost.order_lines l JOIN ghost.orders o USING(order_id) WHERE (o.placed_at AT TIME ZONE 'America/Chicago')::date > lo AND (o.placed_at AT TIME ZONE 'America/Chicago')::date <= hi ON CONFLICT(order_line_key) DO NOTHING;
 GET DIAGNOSTICS n=ROW_COUNT; counts=counts||jsonb_build_object('order_lines',n);
 INSERT INTO analytics.fact_shipment_line SELECT l.order_line_id,(e.occurred_at AT TIME ZONE 'America/Chicago')::date,l.product_id,o.customer_id,l.quantity,l.quantity*l.unit_price,l.quantity*p.unit_cost,o.currency FROM ghost.order_lines l JOIN ghost.orders o USING(order_id) JOIN ghost.fulfillment_events e USING(order_id) JOIN ghost.products p USING(product_id) WHERE o.status='SHIPPED' AND e.event_type='SHIPPED' AND (e.occurred_at AT TIME ZONE 'America/Chicago')::date > lo AND (e.occurred_at AT TIME ZONE 'America/Chicago')::date <= hi ON CONFLICT(order_line_key) DO NOTHING;
 GET DIAGNOSTICS n=ROW_COUNT; counts=counts||jsonb_build_object('shipment_lines',n);
 INSERT INTO analytics.fact_inventory_movement SELECT movement_id,(occurred_at AT TIME ZONE 'America/Chicago')::date,product_id,from_location_id,to_location_id,movement_type,quantity,reference_type,reference_id FROM ghost.inventory_movements WHERE (occurred_at AT TIME ZONE 'America/Chicago')::date > lo AND (occurred_at AT TIME ZONE 'America/Chicago')::date <= hi ON CONFLICT(movement_key) DO NOTHING;
 GET DIAGNOSTICS n=ROW_COUNT; counts=counts||jsonb_build_object('movements',n);
 INSERT INTO analytics.fact_purchase_line SELECT l.purchase_order_line_id,p.po_number,p.ordered_on,p.expected_delivery_on,l.product_id,l.supplier_id,l.quantity_ordered,l.unit_cost,l.quantity_ordered*l.unit_cost,p.currency FROM ghost.purchase_order_lines l JOIN ghost.purchase_orders p USING(purchase_order_id) WHERE p.ordered_on > lo AND p.ordered_on <= hi ON CONFLICT(purchase_line_key) DO NOTHING;
 GET DIAGNOSTICS n=ROW_COUNT; counts=counts||jsonb_build_object('purchase_lines',n);
 INSERT INTO analytics.fact_receipt SELECT r.receipt_id,r.receipt_code,r.purchase_order_line_id,(r.received_at AT TIME ZONE 'America/Chicago')::date,r.product_id,l.supplier_id,r.location_id,r.movement_id,r.quantity_received FROM ghost.inbound_receipts r JOIN ghost.purchase_order_lines l USING(purchase_order_line_id) WHERE (r.received_at AT TIME ZONE 'America/Chicago')::date > lo AND (r.received_at AT TIME ZONE 'America/Chicago')::date <= hi ON CONFLICT(receipt_key) DO NOTHING;
 GET DIAGNOSTICS n=ROW_COUNT; counts=counts||jsonb_build_object('receipts',n);
 INSERT INTO analytics.fact_pick_task SELECT t.pick_task_id,o.order_number,(e.occurred_at AT TIME ZONE 'America/Chicago')::date,t.employee_id,t.estimated_route_ft,t.estimated_pick_minutes FROM ghost.pick_tasks t JOIN ghost.orders o USING(order_id) JOIN ghost.fulfillment_events e USING(order_id) WHERE t.task_status='COMPLETED' AND e.event_type='SHIPPED' AND (e.occurred_at AT TIME ZONE 'America/Chicago')::date > lo AND (e.occurred_at AT TIME ZONE 'America/Chicago')::date <= hi ON CONFLICT(pick_task_key) DO NOTHING;
 GET DIAGNOSTICS n=ROW_COUNT; counts=counts||jsonb_build_object('pick_tasks',n);
 INSERT INTO analytics.fact_daily_operations SELECT operating_date,opening_inventory,closing_inventory,opening_backlog,closing_backlog,new_orders,shipped_orders,shipped_units,units_received,units_deferred_receiving,purchase_orders_created,units_ordered,purchase_value FROM ghost.daily_operations WHERE operating_date > lo AND operating_date <= hi ON CONFLICT(date_key) DO NOTHING;
 GET DIAGNOSTICS n=ROW_COUNT; counts=counts||jsonb_build_object('daily_operations',n);
 INSERT INTO analytics.fact_inventory_location_daily SELECT * FROM analytics.inventory_location_snapshot_source WHERE date_key>lo AND date_key<=hi ON CONFLICT DO NOTHING;
 GET DIAGNOSTICS n=ROW_COUNT; counts=counts||jsonb_build_object('location_snapshots',n);
 INSERT INTO analytics.fact_inventory_product_daily SELECT * FROM analytics.inventory_product_snapshot_source WHERE date_key>lo AND date_key<=hi ON CONFLICT DO NOTHING;
 GET DIAGNOSTICS n=ROW_COUNT; counts=counts||jsonb_build_object('product_snapshots',n);
 IF (SELECT count(*) FROM analytics.load_validation WHERE status='PASS')<>14 OR EXISTS(SELECT 1 FROM analytics.load_validation WHERE status<>'PASS') THEN RAISE EXCEPTION 'Fact reconciliation failed'; END IF;
 IF EXISTS(SELECT 1 FROM analytics.fact_daily_operations d FULL JOIN analytics.inventory_snapshot_daily s USING(date_key) WHERE d.date_key IS NULL OR s.date_key IS NULL OR d.closing_inventory IS DISTINCT FROM s.closing_units OR d.shipped_units IS DISTINCT FROM s.shipped_units OR d.received_units IS DISTINCT FROM s.received_units) THEN RAISE EXCEPTION 'Snapshot reconciliation failed'; END IF;
 IF EXISTS(SELECT 1 FROM (SELECT * FROM analytics.inventory_location_snapshot_source EXCEPT SELECT * FROM analytics.fact_inventory_location_daily) x) OR EXISTS(SELECT 1 FROM (SELECT * FROM analytics.fact_inventory_location_daily EXCEPT SELECT * FROM analytics.inventory_location_snapshot_source) x) THEN RAISE EXCEPTION 'Location snapshot mismatch'; END IF;
 IF EXISTS(SELECT 1 FROM (SELECT * FROM analytics.inventory_product_snapshot_source EXCEPT SELECT * FROM analytics.fact_inventory_product_daily) x) OR EXISTS(SELECT 1 FROM (SELECT * FROM analytics.fact_inventory_product_daily EXCEPT SELECT * FROM analytics.inventory_product_snapshot_source) x) THEN RAISE EXCEPTION 'Product snapshot mismatch'; END IF;
 IF hi>lo THEN UPDATE analytics.etl_watermark SET through_date=hi,updated_at=clock_timestamp() WHERE pipeline_name='dimensional_daily'; END IF;
 UPDATE analytics.etl_execution SET status=CASE WHEN hi=lo THEN 'NO_CHANGE' ELSE 'SUCCESS' END,finished_at=clock_timestamp(),loaded_counts=counts WHERE execution_id=run_key;
 RETURN jsonb_build_object('execution_id',run_key,'status',CASE WHEN hi=lo THEN 'NO_CHANGE' ELSE 'SUCCESS' END,'through',hi,'counts',counts);
 EXCEPTION WHEN OTHERS THEN
 GET STACKED DIAGNOSTICS err=RETURNED_SQLSTATE;
 UPDATE analytics.etl_execution SET status='FAILURE',finished_at=clock_timestamp(),error_class=err WHERE execution_id=run_key;
 RETURN jsonb_build_object('execution_id',run_key,'status','FAILURE','sqlstate',err);
 END;
END $$;
REVOKE EXECUTE ON FUNCTION analytics.refresh_incremental() FROM PUBLIC;
