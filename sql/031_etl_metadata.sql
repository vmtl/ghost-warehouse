-- Operational metadata for committed-day incremental ETL. Isolated analytics lab.
CREATE TABLE analytics.etl_watermark (
 pipeline_name text PRIMARY KEY,
 through_date date NOT NULL REFERENCES analytics.dim_date,
 updated_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE TABLE analytics.etl_execution (
 execution_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 pipeline_name text NOT NULL,
 started_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 finished_at timestamptz,
 status text NOT NULL CHECK(status IN ('RUNNING','SUCCESS','FAILURE','NO_CHANGE')),
 from_exclusive date,
 through_date date,
 loaded_counts jsonb NOT NULL DEFAULT '{}'::jsonb,
 error_class text,
 CHECK((status='RUNNING')=(finished_at IS NULL))
);
CREATE TABLE analytics.etl_lineage (
 target_name text PRIMARY KEY, grain text NOT NULL, source_relations text[] NOT NULL,
 event_date_rule text NOT NULL, transformation text NOT NULL
);
INSERT INTO analytics.etl_lineage VALUES
 ('fact_order_line','order line',ARRAY['ghost.orders','ghost.order_lines'],'Chicago placed date','quantity times unit price; ordered demand, not revenue'),
 ('fact_shipment_line','shipped order line',ARRAY['ghost.orders','ghost.order_lines','ghost.fulfillment_events','ghost.products'],'Chicago SHIPPED event date','quantity times price and static modeled unit cost'),
 ('fact_inventory_movement','movement',ARRAY['ghost.inventory_movements'],'Chicago movement date','signed endpoints retained; quantity positive'),
 ('fact_purchase_line','purchase order line',ARRAY['ghost.purchase_orders','ghost.purchase_order_lines'],'ordered_on','quantity times purchase unit cost'),
 ('fact_receipt','receipt',ARRAY['ghost.inbound_receipts','ghost.purchase_order_lines'],'Chicago receipt date','supplier resolved from purchase line'),
 ('fact_pick_task','completed pick task',ARRAY['ghost.pick_tasks','ghost.orders','ghost.fulfillment_events'],'Chicago shipment date','modeled route and duration'),
 ('fact_daily_operations','operating day',ARRAY['ghost.daily_operations'],'operating_date','daily committed measures'),
 ('fact_inventory_location_daily','date / product / location',ARRAY['analytics.fact_inventory_movement','analytics.dim_product','analytics.fact_daily_operations'],'operating date close','signed cumulative movement balances; positive stock only'),
 ('fact_inventory_product_daily','date / product',ARRAY['analytics.fact_inventory_location_daily','analytics.fact_order_line','analytics.fact_shipment_line','analytics.fact_receipt','analytics.dim_product','ghost.financial_assumptions'],'operating date close','dense catalog, zero stock explicit, modeled carrying cost'),
 ('dimension_version','entity / business key / observation date',ARRAY['analytics.dim_product','analytics.dim_supplier','analytics.dim_location'],'observed date, not retroactive','SCD2 attribute change detection');
CREATE VIEW analytics.etl_monitor AS SELECT w.pipeline_name,w.through_date,w.updated_at,
 (SELECT max(operating_date) FROM ghost.daily_operations) source_through,
 (SELECT count(*) FROM ghost.daily_operations d WHERE d.operating_date>w.through_date) pending_days,
 e.execution_id,e.status,e.started_at,e.finished_at,e.loaded_counts,e.error_class
 FROM analytics.etl_watermark w LEFT JOIN LATERAL (SELECT * FROM analytics.etl_execution x WHERE x.pipeline_name=w.pipeline_name ORDER BY execution_id DESC LIMIT 1) e ON true;
