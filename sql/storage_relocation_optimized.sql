-- Snapshot-specific benchmark: drawer-source SKUs fit 2 per drawer and 12 per shelf; shelf-source SKUs fit 1 per shelf; both fit 1 per pallet/floor slot. Validate candidate capacities before use. Not a general-purpose allocator.
CREATE OR REPLACE FUNCTION reporting.plan_storage_relocation_optimized()
 RETURNS TABLE(source_location_id bigint, destination_location_id bigint, sku text, quantity numeric)
 LANGUAGE sql
 STABLE
 SET search_path TO 'pg_catalog', 'reporting', 'ghost'
AS $function$
WITH src AS MATERIALIZED (SELECT e.location_id,e.sku,e.storage_type,(e.on_hand-e.conservative_unit_capacity)::int demand FROM reporting.storage_capacity_exceptions e),
slots AS MATERIALIZED (SELECT l.location_id,l.storage_type,row_number() OVER(PARTITION BY l.storage_type ORDER BY l.pick_priority NULLS LAST,l.location_code) rn FROM ghost.locations l JOIN reporting.storage_utilization u USING(location_id) JOIN ghost.zones z USING(zone_id) WHERE l.active AND NOT l.secure AND z.zone_type='STORAGE' AND u.units=0),
shelf_chunks AS (SELECT s.*,g,least(12,demand-12*(g-1)) qty FROM src s CROSS JOIN LATERAL generate_series(1,(demand+11)/12) g WHERE s.storage_type='PARTS_DRAWER'),
ranked_shelf AS (SELECT *,row_number() OVER(ORDER BY qty DESC,location_id,g) rn FROM shelf_chunks),
shelf_plan AS MATERIALIZED (SELECT s.location_id source_id,l.location_id dest_id,s.sku,s.qty FROM ranked_shelf s JOIN slots l ON l.storage_type='SHELVING' AND l.rn=s.rn WHERE s.rn<= (SELECT count(*) FROM slots WHERE storage_type='SHELVING')- (SELECT greatest(0,sum(demand)-(SELECT count(*) FROM slots WHERE storage_type IN ('PALLET_RACK','FLOOR_BAY'))) FROM src WHERE storage_type='SHELVING')/2),
remaining AS (SELECT s.*,s.demand-coalesce((SELECT sum(p.qty) FROM shelf_plan p WHERE p.source_id=s.location_id),0)::int rem FROM src s),
drawer_chunks AS (SELECT s.*,g,least(2,rem-2*(g-1)) qty FROM remaining s CROSS JOIN LATERAL generate_series(1,(rem+1)/2) g WHERE s.storage_type='PARTS_DRAWER'),
drawer_plan AS MATERIALIZED (SELECT s.location_id source_id,l.location_id dest_id,s.sku,s.qty FROM (SELECT *,row_number() OVER(ORDER BY qty DESC,location_id,g) rn FROM drawer_chunks) s JOIN slots l ON l.storage_type='PARTS_DRAWER' AND l.rn=s.rn),
single_slots AS (SELECT l.location_id,row_number() OVER(ORDER BY l.storage_type,l.rn) rn FROM slots l WHERE l.storage_type IN ('PALLET_RACK','FLOOR_BAY','SHELVING') AND NOT EXISTS(SELECT 1 FROM shelf_plan p WHERE p.dest_id=l.location_id)),
single_demand AS (SELECT s.location_id,s.sku,s.storage_type,g FROM remaining s CROSS JOIN LATERAL generate_series(1,s.rem-coalesce((SELECT sum(p.qty) FROM drawer_plan p WHERE p.source_id=s.location_id),0)::int) g),
single_plan AS (SELECT s.location_id source_id,l.location_id dest_id,s.sku,1 qty FROM (SELECT *,row_number() OVER(ORDER BY CASE WHEN storage_type='SHELVING' THEN 0 ELSE 1 END,location_id,g) rn FROM single_demand) s JOIN single_slots l USING(rn))
SELECT source_id,dest_id,sku,qty::numeric FROM shelf_plan UNION ALL SELECT source_id,dest_id,sku,qty::numeric FROM drawer_plan UNION ALL SELECT source_id,dest_id,sku,qty::numeric FROM single_plan
$function$
;
REVOKE ALL ON FUNCTION reporting.plan_storage_relocation_optimized() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION reporting.plan_storage_relocation_optimized() TO ghost_web_app,ghost_web_reader;
