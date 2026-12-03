-- Centralized quality registry, current evaluation and durable run results.
CREATE TABLE analytics.quality_rule (
 rule_id text PRIMARY KEY, quality_dimension text NOT NULL, severity text NOT NULL CHECK(severity IN ('CRITICAL','HIGH','MEDIUM')), description text NOT NULL
);
INSERT INTO analytics.quality_rule VALUES
 ('order_lines','Completeness','CRITICAL','Order-line counts and ordered value match source'),
 ('shipment_lines','Completeness','CRITICAL','Shipment-line counts match source'),
 ('shipment_daily_financials','Accuracy','CRITICAL','Daily revenue and modeled cost reconcile'),
 ('inventory_movement_rows','Completeness','CRITICAL','Movement counts match source'),
 ('inventory_balance_by_location','Accuracy','CRITICAL','Ledger balances match by product and location'),
 ('purchase_lines','Consistency','CRITICAL','Purchase counts and commitments match source'),
 ('receipt_lines','Consistency','CRITICAL','Receipt counts and quantities match source'),
 ('pick_tasks','Consistency','HIGH','Picking counts and modeled minutes match source'),
 ('daily_operations','Consistency','CRITICAL','Daily operations match source'),
 ('product_dimension','Completeness','HIGH','Product dimension count matches source'),
 ('location_dimension','Completeness','HIGH','Location dimension count matches source'),
 ('customer_dimension','Completeness','HIGH','Customer dimension count matches source'),
 ('supplier_dimension','Completeness','HIGH','Supplier dimension count matches source'),
 ('employee_dimension','Completeness','HIGH','Employee dimension count matches source'),
 ('contiguous_versions','Consistency','HIGH','Historical dimension intervals are contiguous'),
 ('one_current_per_key','Uniqueness','CRITICAL','Exactly one current version per business key'),
 ('current_matches_observation','Accuracy','HIGH','Current version matches observed dimension'),
 ('snapshot_daily_totals','Accuracy','CRITICAL','Every completed date reconciles inventory, shipments and receipts'),
 ('snapshot_location_rows','Accuracy','CRITICAL','Location snapshots match reconstructed ledger'),
 ('snapshot_product_rows','Accuracy','CRITICAL','Product snapshots match dense product source'),
 ('product_snapshot_coverage','Completeness','HIGH','Every product has a snapshot for each operating date'),
 ('master_measure_validity','Validity','HIGH','Product cost and physical measures are valid'),
 ('watermark_alignment','Timeliness','HIGH','ETL checkpoint matches latest completed source date'),
 ('source_calendar','Consistency','CRITICAL','Source operating dates are contiguous, excluding Sundays'),
 ('fact_history_present','Completeness','CRITICAL','Historical operating data exists'),
 ('receipt_reference_match','Referential integrity','CRITICAL','Receipt product and supplier match purchase line and movement');
CREATE VIEW analytics.quality_current AS
WITH evaluated AS (
 SELECT rule rule_id,status FROM analytics.load_validation
 UNION ALL SELECT rule,CASE WHEN passed IS TRUE THEN 'PASS' ELSE 'FAIL' END FROM analytics.dimension_history_validation
 UNION ALL SELECT rule_id,CASE WHEN ok IS TRUE THEN 'PASS' ELSE 'FAIL' END FROM (VALUES
 ('snapshot_daily_totals',NOT EXISTS(SELECT 1 FROM analytics.fact_daily_operations d FULL JOIN analytics.inventory_snapshot_daily s USING(date_key) WHERE d.date_key IS NULL OR s.date_key IS NULL OR d.closing_inventory IS DISTINCT FROM s.closing_units OR d.shipped_units IS DISTINCT FROM s.shipped_units OR d.received_units IS DISTINCT FROM s.received_units)),
 ('snapshot_location_rows',NOT EXISTS((SELECT * FROM analytics.inventory_location_snapshot_source EXCEPT SELECT * FROM analytics.fact_inventory_location_daily) UNION ALL (SELECT * FROM analytics.fact_inventory_location_daily EXCEPT SELECT * FROM analytics.inventory_location_snapshot_source))),
 ('snapshot_product_rows',NOT EXISTS((SELECT * FROM analytics.inventory_product_snapshot_source EXCEPT SELECT * FROM analytics.fact_inventory_product_daily) UNION ALL (SELECT * FROM analytics.fact_inventory_product_daily EXCEPT SELECT * FROM analytics.inventory_product_snapshot_source))),
 ('product_snapshot_coverage',NOT EXISTS(SELECT 1 FROM analytics.fact_daily_operations d LEFT JOIN (SELECT date_key,count(*) n FROM analytics.fact_inventory_product_daily GROUP BY date_key) s USING(date_key) WHERE coalesce(s.n,0)<>(SELECT count(*) FROM analytics.dim_product))),
 ('master_measure_validity',NOT EXISTS(SELECT 1 FROM analytics.dim_product WHERE unit_cost IS NULL OR unit_cost<0 OR package_volume_m3 IS NULL OR package_volume_m3<=0 OR weight_kg IS NULL OR weight_kg<=0)),
 ('watermark_alignment',(SELECT through_date FROM analytics.etl_watermark WHERE pipeline_name='dimensional_daily')=(SELECT max(operating_date) FROM ghost.daily_operations)),
 ('source_calendar',NOT EXISTS(SELECT 1 FROM (SELECT operating_date,lag(operating_date) OVER(ORDER BY operating_date) prev FROM ghost.daily_operations) d WHERE operating_date<>coalesce(prev+CASE WHEN extract(isodow FROM prev)=6 THEN 2 ELSE 1 END,date '2025-12-01') OR extract(isodow FROM operating_date)=7)),
 ('fact_history_present',EXISTS(SELECT 1 FROM analytics.fact_daily_operations)),
 ('receipt_reference_match',NOT EXISTS(SELECT 1 FROM analytics.fact_receipt r JOIN analytics.fact_purchase_line p USING(purchase_line_key) JOIN analytics.fact_inventory_movement m USING(movement_key) WHERE r.product_key IS DISTINCT FROM p.product_key OR r.supplier_key IS DISTINCT FROM p.supplier_key OR r.product_key IS DISTINCT FROM m.product_key OR r.location_key IS DISTINCT FROM m.to_location_key OR r.quantity_received IS DISTINCT FROM m.quantity OR m.movement_type<>'RECEIPT'))
 ) x(rule_id,ok)
)
SELECT r.*,coalesce(e.status,'NOT_EVALUATED') status FROM analytics.quality_rule r LEFT JOIN evaluated e USING(rule_id);
CREATE TABLE analytics.quality_run (
 run_key bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 evaluated_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 source_through date,
 warehouse_through date
);
CREATE TABLE analytics.quality_result (
 run_key bigint NOT NULL REFERENCES analytics.quality_run,
 rule_id text NOT NULL REFERENCES analytics.quality_rule,
 status text NOT NULL CHECK(status IN ('PASS','FAIL','NOT_EVALUATED')),
 PRIMARY KEY(run_key,rule_id)
);
CREATE FUNCTION analytics.capture_quality() RETURNS bigint LANGUAGE plpgsql AS $$
DECLARE k bigint;
BEGIN
 PERFORM pg_advisory_xact_lock(612008);
 INSERT INTO analytics.quality_run(source_through,warehouse_through) SELECT (SELECT max(operating_date) FROM ghost.daily_operations),(SELECT through_date FROM analytics.etl_watermark WHERE pipeline_name='dimensional_daily') RETURNING run_key INTO k;
 INSERT INTO analytics.quality_result SELECT k,rule_id,status FROM analytics.quality_current;
 RETURN k;
END $$;
REVOKE EXECUTE ON FUNCTION analytics.capture_quality() FROM PUBLIC;
CREATE VIEW analytics.quality_history AS
SELECT r.run_key,r.evaluated_at,r.source_through,r.warehouse_through,count(*) rules,count(*) FILTER(WHERE q.status='PASS') passed,count(*) FILTER(WHERE q.status='FAIL') failed,count(*) FILTER(WHERE q.status='NOT_EVALUATED') not_evaluated
FROM analytics.quality_run r JOIN analytics.quality_result q USING(run_key) GROUP BY r.run_key;
CREATE VIEW analytics.quality_latest AS SELECT q.rule_id,r.quality_dimension,r.severity,r.description,q.status FROM analytics.quality_result q JOIN analytics.quality_rule r USING(rule_id) WHERE q.run_key=(SELECT max(run_key) FROM analytics.quality_run);
