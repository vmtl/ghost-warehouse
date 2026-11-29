CREATE OR REPLACE FUNCTION reporting.plan_storage_relocation_general()
 RETURNS TABLE(source_location_id bigint, destination_location_id bigint, sku text, quantity numeric)
 LANGUAGE plpgsql
 STABLE
 SET search_path TO 'pg_catalog', 'reporting', 'ghost'
AS $function$
DECLARE profile record; remaining jsonb; batch jsonb;
BEGIN
 SELECT coalesce(jsonb_object_agg(e.location_id::text,greatest(e.on_hand-e.conservative_unit_capacity,0)),'{}'::jsonb) INTO remaining FROM reporting.storage_capacity_exceptions e;
 FOR profile IN
 SELECT l.storage_type,l.capacity_units,l.max_weight_kg,l.length_cm,l.width_cm,l.height_cm,l.capacity_volume_m3,
 array_agg(l.location_id ORDER BY l.pick_priority NULLS LAST,l.location_code) ids
 FROM ghost.locations l JOIN reporting.storage_utilization u USING(location_id) JOIN ghost.zones z USING(zone_id)
 WHERE l.active AND NOT l.secure AND z.zone_type='STORAGE' AND u.units=0
 GROUP BY 1,2,3,4,5,6,7
 ORDER BY (SELECT max(c.max_units) FROM reporting.storage_compatibility c WHERE c.storage_type=l.storage_type AND c.capacity_units=l.capacity_units AND c.max_weight_kg=l.max_weight_kg AND c.length_cm=l.length_cm AND c.width_cm=l.width_cm AND c.height_cm=l.height_cm AND c.capacity_volume_m3=l.capacity_volume_m3) DESC NULLS LAST,l.storage_type,l.capacity_units,l.max_weight_kg,l.length_cm,l.width_cm,l.height_cm,l.capacity_volume_m3
 LOOP
 WITH eligible AS MATERIALIZED (
 SELECT e.location_id,e.sku AS product_sku,(remaining->>e.location_id::text)::numeric need,c.max_units cap
 FROM reporting.storage_capacity_exceptions e JOIN reporting.storage_compatibility c ON c.sku=e.sku
 WHERE c.storage_type=profile.storage_type AND c.capacity_units=profile.capacity_units AND c.max_weight_kg=profile.max_weight_kg AND c.length_cm=profile.length_cm AND c.width_cm=profile.width_cm AND c.height_cm=profile.height_cm AND c.capacity_volume_m3=profile.capacity_volume_m3 AND c.max_units>0 AND (remaining->>e.location_id::text)::numeric>0),
 chunks AS (SELECT e.*,g,least(e.cap,e.need-e.cap*(g-1)) qty FROM eligible e CROSS JOIN LATERAL generate_series(1,least(cardinality(profile.ids),ceil(e.need/e.cap)::int)) g),
 ranked AS (SELECT *,row_number() OVER(ORDER BY qty DESC,location_id,g) rn FROM chunks),
 assigned AS (SELECT r.location_id src,profile.ids[r.rn::int] dst,r.product_sku,r.qty FROM ranked r WHERE r.rn<=cardinality(profile.ids))
 SELECT coalesce(jsonb_agg(to_jsonb(a)),'[]'::jsonb) INTO batch FROM assigned a;
 RETURN QUERY SELECT a.src,a.dst,a.product_sku,a.qty FROM jsonb_to_recordset(batch) AS a(src bigint,dst bigint,product_sku text,qty numeric);
 SELECT remaining || coalesce(jsonb_object_agg(x.src::text,(remaining->>x.src::text)::numeric-x.qty),'{}'::jsonb) INTO remaining FROM (SELECT a.src,sum(a.qty) qty FROM jsonb_to_recordset(batch) AS a(src bigint,qty numeric) GROUP BY a.src) x;
 END LOOP;
END;
$function$
;
REVOKE ALL ON FUNCTION reporting.plan_storage_relocation_general() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION reporting.plan_storage_relocation_general() TO ghost_web_app,ghost_web_reader;
