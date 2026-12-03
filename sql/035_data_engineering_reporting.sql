-- Publish only curated read-only analytics reporting views.
CREATE VIEW analytics.warehouse_inventory AS
SELECT 'dim_date'::text entity,'Dimension'::text entity_type,count(*) AS records FROM analytics.dim_date
UNION ALL
SELECT 'dim_product'::text entity,'Dimension'::text entity_type,count(*) AS records FROM analytics.dim_product
UNION ALL
SELECT 'dim_location'::text entity,'Dimension'::text entity_type,count(*) AS records FROM analytics.dim_location
UNION ALL
SELECT 'dim_customer'::text entity,'Dimension'::text entity_type,count(*) AS records FROM analytics.dim_customer
UNION ALL
SELECT 'dim_supplier'::text entity,'Dimension'::text entity_type,count(*) AS records FROM analytics.dim_supplier
UNION ALL
SELECT 'dim_employee'::text entity,'Dimension'::text entity_type,count(*) AS records FROM analytics.dim_employee
UNION ALL
SELECT 'fact_order_line'::text entity,'Fact'::text entity_type,count(*) AS records FROM analytics.fact_order_line
UNION ALL
SELECT 'fact_shipment_line'::text entity,'Fact'::text entity_type,count(*) AS records FROM analytics.fact_shipment_line
UNION ALL
SELECT 'fact_inventory_movement'::text entity,'Fact'::text entity_type,count(*) AS records FROM analytics.fact_inventory_movement
UNION ALL
SELECT 'fact_purchase_line'::text entity,'Fact'::text entity_type,count(*) AS records FROM analytics.fact_purchase_line
UNION ALL
SELECT 'fact_receipt'::text entity,'Fact'::text entity_type,count(*) AS records FROM analytics.fact_receipt
UNION ALL
SELECT 'fact_pick_task'::text entity,'Fact'::text entity_type,count(*) AS records FROM analytics.fact_pick_task
UNION ALL
SELECT 'fact_daily_operations'::text entity,'Fact'::text entity_type,count(*) AS records FROM analytics.fact_daily_operations
UNION ALL
SELECT 'fact_inventory_location_daily'::text entity,'Fact'::text entity_type,count(*) AS records FROM analytics.fact_inventory_location_daily
UNION ALL
SELECT 'fact_inventory_product_daily'::text entity,'Fact'::text entity_type,count(*) AS records FROM analytics.fact_inventory_product_daily
UNION ALL
SELECT 'dimension_version'::text entity,'History'::text entity_type,count(*) AS records FROM analytics.dimension_version;
CREATE VIEW analytics.schema_relationships AS
SELECT c.relname AS fact_table,a.attname AS foreign_key,p.relname AS referenced_table,b.attname AS referenced_key
FROM pg_constraint k JOIN pg_class c ON c.oid=k.conrelid JOIN pg_class p ON p.oid=k.confrelid
JOIN pg_namespace n ON n.oid=c.relnamespace
CROSS JOIN LATERAL unnest(k.conkey,k.confkey) x(src,dst)
JOIN pg_attribute a ON a.attrelid=c.oid AND a.attnum=x.src
JOIN pg_attribute b ON b.attrelid=p.oid AND b.attnum=x.dst
WHERE k.contype='f' AND n.nspname='analytics' AND c.relname LIKE 'fact_%';
CREATE VIEW analytics.etl_recent_executions AS SELECT execution_id,pipeline_name,status,started_at,finished_at,from_exclusive,through_date,loaded_counts,error_class FROM analytics.etl_execution;
GRANT USAGE ON SCHEMA analytics TO ghost_web_app;
GRANT SELECT ON analytics.warehouse_inventory,analytics.schema_relationships,analytics.etl_monitor,analytics.etl_recent_executions,analytics.etl_lineage,analytics.quality_history,analytics.quality_latest,analytics.inventory_snapshot_daily TO ghost_web_app;
