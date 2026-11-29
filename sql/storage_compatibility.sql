CREATE OR REPLACE VIEW reporting.storage_compatibility AS
WITH types AS (SELECT DISTINCT storage_type,capacity_units,max_weight_kg,length_cm,width_cm,height_cm,capacity_volume_m3 FROM ghost.locations WHERE active AND NOT secure)
SELECT p.product_id,p.sku,t.storage_type,t.capacity_units,t.max_weight_kg,t.length_cm,t.width_cm,t.height_cm,t.capacity_volume_m3,
greatest(0,floor(least(t.capacity_units,t.max_weight_kg/nullif(p.weight_kg,0),t.capacity_volume_m3*1000000/nullif(p.package_length_cm*p.package_width_cm*p.package_height_cm,0),floor(t.length_cm/nullif(p.package_length_cm,0))*floor(t.width_cm/nullif(p.package_width_cm,0))*floor(t.height_cm/nullif(p.package_height_cm,0))))) AS max_units
FROM ghost.products p CROSS JOIN types t WHERE p.active AND p.weight_kg>0 AND p.package_length_cm>0 AND p.package_width_cm>0 AND p.package_height_cm>0;
GRANT SELECT ON reporting.storage_compatibility TO ghost_web_app,ghost_web_reader;