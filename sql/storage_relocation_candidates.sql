CREATE OR REPLACE VIEW reporting.storage_relocation_demand AS
SELECT p.product_id,e.sku,sum(greatest(e.on_hand-e.conservative_unit_capacity,0)) AS excess_units
FROM reporting.storage_capacity_exceptions e JOIN ghost.products p USING(sku) GROUP BY p.product_id,e.sku;
CREATE OR REPLACE VIEW reporting.storage_relocation_candidates AS
SELECT d.product_id,d.sku,l.location_id,l.location_code,l.storage_type,c.max_units AS available_units,l.pick_priority
FROM reporting.storage_relocation_demand d JOIN reporting.storage_compatibility c USING(product_id,sku)
JOIN ghost.locations l ON l.storage_type=c.storage_type AND l.capacity_units=c.capacity_units AND l.max_weight_kg=c.max_weight_kg AND l.length_cm=c.length_cm AND l.width_cm=c.width_cm AND l.height_cm=c.height_cm AND l.capacity_volume_m3=c.capacity_volume_m3
JOIN ghost.zones z USING(zone_id) JOIN reporting.storage_utilization u USING(location_id)
WHERE l.active AND NOT l.secure AND z.zone_type='STORAGE' AND u.units=0 AND c.max_units>0;
GRANT SELECT ON reporting.storage_relocation_demand,reporting.storage_relocation_candidates TO ghost_web_app,ghost_web_reader;