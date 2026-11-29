CREATE OR REPLACE VIEW reporting.storage_capacity_exceptions AS
SELECT u.location_id,u.location_code,u.storage_type,p.sku,p.product_name,i.on_hand,
floor(least(l.capacity_units,l.max_weight_kg/nullif(p.weight_kg,0),l.capacity_volume_m3*1000000/nullif(p.package_length_cm*p.package_width_cm*p.package_height_cm,0),floor(l.length_cm/nullif(p.package_length_cm,0))*floor(l.width_cm/nullif(p.package_width_cm,0))*floor(l.height_cm/nullif(p.package_height_cm,0)))) AS conservative_unit_capacity,
u.volume_pct,u.weight_pct,u.unit_pct
FROM reporting.storage_utilization u JOIN ghost.locations l USING(location_id) JOIN ghost.inventory_balance i USING(location_id) JOIN ghost.products p USING(product_id)
WHERE i.on_hand>0 AND (u.volume_pct>100 OR u.weight_pct>100 OR u.unit_pct>100)
AND (SELECT count(*) FROM ghost.inventory_balance x WHERE x.location_id=u.location_id AND x.on_hand>0)=1;
GRANT SELECT ON reporting.storage_capacity_exceptions TO ghost_web_app,ghost_web_reader;