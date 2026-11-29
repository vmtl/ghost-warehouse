CREATE OR REPLACE FUNCTION reporting.plan_storage_relocation()
RETURNS TABLE(source_location_id bigint,destination_location_id bigint,sku text,quantity numeric)
LANGUAGE plpgsql STABLE SECURITY INVOKER SET search_path=pg_catalog,reporting,ghost AS $$
DECLARE src record; dst record; remaining numeric; used bigint[] := ARRAY[]::bigint[];
BEGIN
 FOR src IN SELECT e.location_id,e.sku,e.storage_type,greatest(e.on_hand-e.conservative_unit_capacity,0) excess FROM reporting.storage_capacity_exceptions e ORDER BY CASE WHEN e.storage_type='SHELVING' THEN 0 ELSE 1 END,excess DESC,e.location_id LOOP
  remaining := src.excess;
  FOR dst IN SELECT c.location_id,c.available_units FROM reporting.storage_relocation_candidates c WHERE c.sku=src.sku AND NOT(c.location_id=ANY(used)) ORDER BY c.available_units DESC,CASE WHEN src.storage_type='SHELVING' AND c.storage_type='SHELVING' THEN 1 ELSE 0 END,c.pick_priority NULLS LAST,c.location_code LOOP
   EXIT WHEN remaining<=0;
   source_location_id:=src.location_id; destination_location_id:=dst.location_id; sku:=src.sku; quantity:=least(remaining,dst.available_units);
   used:=array_append(used,dst.location_id); remaining:=remaining-quantity; RETURN NEXT;
  END LOOP;
 END LOOP;
END;
$$;
REVOKE ALL ON FUNCTION reporting.plan_storage_relocation() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION reporting.plan_storage_relocation() TO ghost_web_app,ghost_web_reader;