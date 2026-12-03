-- Sparse location snapshots and dense product snapshots at committed operating-day close.
CREATE TABLE analytics.fact_inventory_location_daily (
 date_key date NOT NULL REFERENCES analytics.dim_date,
 product_key bigint NOT NULL REFERENCES analytics.dim_product,
 location_key bigint NOT NULL REFERENCES analytics.dim_location,
 closing_units bigint NOT NULL CHECK(closing_units>0),
 inventory_value numeric NOT NULL CHECK(inventory_value>=0),
 occupied_volume_m3 numeric NOT NULL CHECK(occupied_volume_m3>=0),
 occupied_weight_kg numeric NOT NULL CHECK(occupied_weight_kg>=0),
 PRIMARY KEY(date_key,product_key,location_key)
);
CREATE INDEX inventory_location_daily_location_idx ON analytics.fact_inventory_location_daily(location_key,date_key);
CREATE TABLE analytics.fact_inventory_product_daily (
 date_key date NOT NULL REFERENCES analytics.dim_date,
 product_key bigint NOT NULL REFERENCES analytics.dim_product,
 closing_units bigint NOT NULL CHECK(closing_units>=0),
 occupied_locations bigint NOT NULL CHECK(occupied_locations>=0),
 ordered_units bigint NOT NULL CHECK(ordered_units>=0),
 shipped_units bigint NOT NULL CHECK(shipped_units>=0),
 received_units bigint NOT NULL CHECK(received_units>=0),
 inventory_value numeric NOT NULL CHECK(inventory_value>=0),
 annual_carrying_pct numeric NOT NULL CHECK(annual_carrying_pct>=0),
 estimated_daily_carrying_cost numeric NOT NULL CHECK(estimated_daily_carrying_cost>=0),
 PRIMARY KEY(date_key,product_key)
);
CREATE INDEX inventory_product_daily_product_idx ON analytics.fact_inventory_product_daily(product_key,date_key);
CREATE VIEW analytics.inventory_location_snapshot_source AS
WITH deltas AS (
 SELECT m.date_key,m.product_key,v.location_key,sum(v.delta) AS delta
 FROM analytics.fact_inventory_movement m
 CROSS JOIN LATERAL (VALUES(m.from_location_key,-m.quantity::bigint),(m.to_location_key,m.quantity::bigint)) v(location_key,delta)
 WHERE v.location_key IS NOT NULL GROUP BY 1,2,3
), balances AS (
 SELECT d.date_key,m.product_key,m.location_key,sum(m.delta)::bigint closing_units
 FROM analytics.fact_daily_operations d JOIN deltas m ON m.date_key<=d.date_key
 GROUP BY 1,2,3 HAVING sum(m.delta)<>0
)
SELECT b.*,b.closing_units*p.unit_cost inventory_value,b.closing_units*p.package_volume_m3 occupied_volume_m3,b.closing_units*p.weight_kg occupied_weight_kg
FROM balances b JOIN analytics.dim_product p USING(product_key);
CREATE VIEW analytics.inventory_product_snapshot_source AS
WITH stock AS (
 SELECT date_key,product_key,sum(closing_units)::bigint closing_units,count(*) occupied_locations,sum(inventory_value) inventory_value
 FROM analytics.fact_inventory_location_daily GROUP BY 1,2
), demand AS (
 SELECT order_date_key date_key,product_key,sum(quantity)::bigint units FROM analytics.fact_order_line GROUP BY 1,2
), shipment AS (
 SELECT shipment_date_key date_key,product_key,sum(quantity)::bigint units FROM analytics.fact_shipment_line GROUP BY 1,2
), receipt AS (
 SELECT receipt_date_key date_key,product_key,sum(quantity_received)::bigint units FROM analytics.fact_receipt GROUP BY 1,2
)
SELECT d.date_key,p.product_key,coalesce(s.closing_units,0) closing_units,coalesce(s.occupied_locations,0) occupied_locations,
 coalesce(o.units,0) ordered_units,coalesce(h.units,0) shipped_units,coalesce(r.units,0) received_units,
 coalesce(s.inventory_value,0) inventory_value,a.carrying_annual_pct annual_carrying_pct,
 coalesce(s.inventory_value,0)*a.carrying_annual_pct/36500 estimated_daily_carrying_cost
FROM analytics.fact_daily_operations d CROSS JOIN analytics.dim_product p
CROSS JOIN ghost.financial_assumptions a
LEFT JOIN stock s ON s.date_key=d.date_key AND s.product_key=p.product_key
LEFT JOIN demand o ON o.date_key=d.date_key AND o.product_key=p.product_key
LEFT JOIN shipment h ON h.date_key=d.date_key AND h.product_key=p.product_key
LEFT JOIN receipt r ON r.date_key=d.date_key AND r.product_key=p.product_key
WHERE a.singleton;
CREATE VIEW analytics.inventory_snapshot_daily AS
SELECT date_key,count(*) catalog_skus,count(*) FILTER(WHERE closing_units>0) stocked_skus,
 count(*) FILTER(WHERE closing_units=0) zero_stock_skus,
 count(*) FILTER(WHERE closing_units=0 AND ordered_units>0) zero_stock_with_demand_skus,
 sum(closing_units) closing_units,sum(inventory_value) inventory_value,
 sum(ordered_units) ordered_units,sum(shipped_units) shipped_units,sum(received_units) received_units,
 sum(estimated_daily_carrying_cost) estimated_operating_day_carrying_cost
FROM analytics.fact_inventory_product_daily GROUP BY date_key;
