CREATE OR REPLACE FUNCTION reporting.plan_storage_relocation_distance()
 RETURNS TABLE(source_location_id bigint, destination_location_id bigint, sku text, quantity numeric)
 LANGUAGE plpgsql
 STABLE
 SET search_path TO 'pg_catalog', 'reporting', 'ghost'
AS $function$
DECLARE r record; d record; used bigint[]:=ARRAY[]::bigint[];
BEGIN
 FOR r IN SELECT p.*,l.storage_type,l.capacity_units,l.max_weight_kg,l.length_cm,l.width_cm,l.height_cm,l.capacity_volume_m3,s.x,s.y,s.corridor FROM reporting.plan_storage_relocation_general() p JOIN ghost.locations l ON l.location_id=p.destination_location_id JOIN reporting.relocation_coordinates s ON s.location_id=p.source_location_id ORDER BY p.quantity DESC,p.source_location_id,p.destination_location_id LOOP
 SELECT l.location_id INTO d FROM ghost.locations l JOIN reporting.storage_utilization u USING(location_id) JOIN ghost.zones z USING(zone_id) JOIN reporting.relocation_coordinates c USING(location_id)
 WHERE l.active AND NOT l.secure AND z.zone_type='STORAGE' AND u.units=0 AND NOT(l.location_id=ANY(used)) AND (l.storage_type,l.capacity_units,l.max_weight_kg,l.length_cm,l.width_cm,l.height_cm,l.capacity_volume_m3)=(r.storage_type,r.capacity_units,r.max_weight_kg,r.length_cm,r.width_cm,r.height_cm,r.capacity_volume_m3)
 ORDER BY reporting.relocation_distance(r.x,r.y,r.corridor,c.x,c.y,c.corridor),l.location_code LIMIT 1;
 IF NOT FOUND THEN RAISE EXCEPTION 'No equivalent destination'; END IF;
 used:=array_append(used,d.location_id);source_location_id:=r.source_location_id;destination_location_id:=d.location_id;sku:=r.sku;quantity:=r.quantity;RETURN NEXT;
 END LOOP;
END;
$function$
;
REVOKE ALL ON FUNCTION reporting.plan_storage_relocation_distance() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION reporting.plan_storage_relocation_distance() TO ghost_web_app,ghost_web_reader;
