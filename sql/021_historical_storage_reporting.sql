-- Reconstruct end-of-day stock from signed movements; no historical snapshots invented.
-- Static product/location master data assumed unchanged during this synthetic experiment.
CREATE VIEW reporting.experiment_storage_daily AS
WITH days AS (
 SELECT operating_date, closing_inventory FROM ghost.daily_operations
), deltas AS (
 SELECT m.product_id,v.location_id,(m.occurred_at AT TIME ZONE 'America/Chicago')::date AS movement_date,
 sum(v.qty)::bigint AS qty
 FROM ghost.inventory_movements m
 CROSS JOIN LATERAL (VALUES(m.from_location_id,-m.quantity),(m.to_location_id,m.quantity)) v(location_id,qty)
 WHERE v.location_id IS NOT NULL GROUP BY 1,2,3
), balances AS (
 SELECT d.operating_date,m.product_id,m.location_id,sum(m.qty)::bigint AS qty
 FROM days d JOIN deltas m ON m.movement_date<=d.operating_date
 GROUP BY 1,2,3 HAVING sum(m.qty)<>0
), stock AS (
 SELECT b.operating_date,b.location_id,sum(b.qty) AS units,
 sum(b.qty*p.weight_kg) AS weight_kg,
 sum(b.qty*p.package_length_cm*p.package_width_cm*p.package_height_cm/1000000) AS volume_m3,
 count(*) FILTER(WHERE b.qty>0) AS skus,
 count(*) FILTER(WHERE b.qty<0) AS negative_pairs,
 count(*) FILTER(WHERE p.weight_kg IS NULL OR p.weight_kg<=0 OR p.package_length_cm IS NULL OR p.package_length_cm<=0 OR p.package_width_cm IS NULL OR p.package_width_cm<=0 OR p.package_height_cm IS NULL OR p.package_height_cm<=0) AS invalid_products
 FROM balances b JOIN ghost.products p USING(product_id) GROUP BY 1,2
), eligible AS (
 SELECT l.* FROM ghost.locations l JOIN ghost.zones z USING(zone_id)
 WHERE l.active AND NOT l.secure AND z.zone_type='STORAGE'
), totals AS (
 SELECT d.operating_date,coalesce(sum(s.units),0) AS reconstructed_units,
 coalesce(sum(s.negative_pairs),0) AS negative_pairs,coalesce(sum(s.invalid_products),0) AS invalid_products
 FROM days d LEFT JOIN stock s USING(operating_date) GROUP BY 1
), storage AS (
 SELECT d.operating_date,count(*) AS eligible_locations,
 count(*) FILTER(WHERE coalesce(s.units,0)>0) AS occupied_locations,
 count(*) FILTER(WHERE coalesce(s.units,0)=0) AS empty_locations,
 count(*) FILTER(WHERE s.skus>1) AS mixed_sku_locations,
 coalesce(sum(s.units),0) AS storage_units,
 coalesce(sum(s.volume_m3),0) AS occupied_volume_m3,
 sum(l.capacity_volume_m3) AS capacity_volume_m3,
 sum(greatest(l.capacity_volume_m3-coalesce(s.volume_m3,0),0)) AS unused_volume_m3,
 count(*) FILTER(WHERE s.units>l.capacity_units OR s.weight_kg>l.max_weight_kg OR s.volume_m3>l.capacity_volume_m3) AS over_capacity_locations,
 count(*) FILTER(WHERE l.capacity_volume_m3 IS NULL OR l.capacity_volume_m3<=0 OR l.capacity_units IS NULL OR l.capacity_units<=0 OR l.max_weight_kg IS NULL OR l.max_weight_kg<=0) AS invalid_locations
 FROM days d CROSS JOIN eligible l LEFT JOIN stock s ON s.operating_date=d.operating_date AND s.location_id=l.location_id
 GROUP BY 1
), fragmentation AS (
 SELECT b.operating_date,count(*) AS sku_location_pairs,count(DISTINCT b.product_id) AS stocked_skus
 FROM balances b JOIN eligible l USING(location_id) WHERE b.qty>0 GROUP BY 1
)
SELECT d.operating_date,t.reconstructed_units,d.closing_inventory,
 s.eligible_locations,s.occupied_locations,s.empty_locations,s.mixed_sku_locations,s.storage_units,
 t.reconstructed_units-s.storage_units AS units_outside_eligible_storage,
 s.occupied_volume_m3,s.capacity_volume_m3,s.unused_volume_m3,
 100*s.occupied_volume_m3/nullif(s.capacity_volume_m3,0) AS volume_utilization_pct,
 100.0*s.occupied_locations/nullif(s.eligible_locations,0) AS location_occupancy_pct,
 s.over_capacity_locations,coalesce(f.sku_location_pairs,0) AS sku_location_pairs,
 coalesce(f.stocked_skus,0) AS stocked_skus,
 f.sku_location_pairs::numeric/nullif(f.stocked_skus,0) AS locations_per_sku,
 t.negative_pairs,t.invalid_products,s.invalid_locations,
 (t.reconstructed_units=d.closing_inventory AND t.negative_pairs=0 AND t.invalid_products=0 AND s.invalid_locations=0 AND s.eligible_locations>0) AS reconciled
FROM days d JOIN totals t USING(operating_date) JOIN storage s USING(operating_date) LEFT JOIN fragmentation f USING(operating_date);
GRANT SELECT ON reporting.experiment_storage_daily TO ghost_web_app;
