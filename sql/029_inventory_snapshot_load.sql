-- Run after 026 in a single repeatable-read transaction on the isolated lab.
SELECT pg_advisory_xact_lock(612008);
DO $$ BEGIN
 IF (SELECT count(*) FROM analytics.load_validation WHERE status='PASS')<>14 THEN RAISE EXCEPTION 'Source facts failed reconciliation'; END IF;
 IF EXISTS(SELECT 1 FROM analytics.inventory_location_snapshot_source WHERE closing_units<0) THEN RAISE EXCEPTION 'Negative historical stock'; END IF;
END $$;
INSERT INTO analytics.fact_inventory_location_daily SELECT * FROM analytics.inventory_location_snapshot_source ON CONFLICT(date_key,product_key,location_key) DO NOTHING;
INSERT INTO analytics.fact_inventory_product_daily SELECT * FROM analytics.inventory_product_snapshot_source ON CONFLICT(date_key,product_key) DO NOTHING;
DO $$ BEGIN
 IF EXISTS(SELECT 1 FROM analytics.fact_daily_operations d FULL JOIN analytics.inventory_snapshot_daily s USING(date_key) WHERE d.date_key IS NULL OR s.date_key IS NULL OR d.closing_inventory IS DISTINCT FROM s.closing_units OR d.shipped_units IS DISTINCT FROM s.shipped_units OR d.received_units IS DISTINCT FROM s.received_units) THEN RAISE EXCEPTION 'Daily snapshot reconciliation failed'; END IF;
 IF EXISTS(SELECT 1 FROM (SELECT * FROM analytics.inventory_location_snapshot_source EXCEPT SELECT * FROM analytics.fact_inventory_location_daily) x) OR EXISTS(SELECT 1 FROM (SELECT * FROM analytics.fact_inventory_location_daily EXCEPT SELECT * FROM analytics.inventory_location_snapshot_source) x) THEN RAISE EXCEPTION 'Location snapshot mismatch'; END IF;
 IF EXISTS(SELECT 1 FROM (SELECT * FROM analytics.inventory_product_snapshot_source EXCEPT SELECT * FROM analytics.fact_inventory_product_daily) x) OR EXISTS(SELECT 1 FROM (SELECT * FROM analytics.fact_inventory_product_daily EXCEPT SELECT * FROM analytics.inventory_product_snapshot_source) x) THEN RAISE EXCEPTION 'Product snapshot mismatch'; END IF;
END $$;
