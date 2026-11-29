CREATE OR REPLACE VIEW reporting.relocation_coordinates AS
SELECT l.location_id,l.location_code,l.access_method,v.ox+(substring(l.aisle from 2)::int-1)*v.dx AS x,v.oy+(substring(l.bay from 2)::int-1)*v.dy AS y,CASE WHEN v.oy=100 THEN 80 ELSE 205 END AS corridor
FROM ghost.locations l JOIN (VALUES ('BLK',20,100,8,9),('SML',150,100,4,7),('MED',20,215,8,7),('HVY',115,215,8,5),('SEC',205,215,8,7)) v(zone,ox,oy,dx,dy) ON split_part(l.location_code,'-',1)=v.zone;
CREATE OR REPLACE FUNCTION reporting.relocation_distance(sx integer,sy integer,sc integer,dx integer,dy integer,dc integer) RETURNS integer LANGUAGE sql IMMUTABLE STRICT AS $$
SELECT CASE WHEN sc=dc AND sx=dx THEN abs(sy-dy) WHEN sc=dc THEN abs(sy-sc)+abs(sx-dx)+abs(dy-dc) ELSE abs(sy-sc)+abs(sx-140)+abs(sc-dc)+abs(dx-140)+abs(dy-dc) END
$$;
CREATE OR REPLACE VIEW reporting.relocation_travel_comparison AS
WITH plans AS MATERIALIZED (
SELECT 'greedy' AS algorithm,p.* FROM reporting.plan_storage_relocation() p UNION ALL
SELECT 'optimized',p.* FROM reporting.plan_storage_relocation_optimized() p UNION ALL
SELECT 'generalized',p.* FROM reporting.plan_storage_relocation_general() p),
dist AS (SELECT p.*,reporting.relocation_distance(s.x,s.y,s.corridor,d.x,d.y,d.corridor) AS feet, s.access_method AS source_access,d.access_method AS destination_access FROM plans p LEFT JOIN reporting.relocation_coordinates s ON s.location_id=p.source_location_id LEFT JOIN reporting.relocation_coordinates d ON d.location_id=p.destination_location_id)
SELECT algorithm,count(*) tasks,sum(quantity) units,count(*) FILTER(WHERE feet IS NULL) missing_routes,sum(feet) distance_ft,round(sum(feet)/240.0/60,2) loaded_travel_hours,round(avg(feet),2) avg_distance_ft,count(*) FILTER(WHERE source_access='FORKLIFT' OR destination_access='FORKLIFT') forklift_endpoint_tasks FROM dist GROUP BY algorithm;
GRANT SELECT ON reporting.relocation_coordinates,reporting.relocation_travel_comparison TO ghost_web_app,ghost_web_reader;