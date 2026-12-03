-- SCD2 history for observed master data; do not invent pre-observation changes.
CREATE TABLE analytics.dimension_version (
 version_key bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 entity_type text NOT NULL CHECK(entity_type IN ('product','supplier','location')),
 business_key bigint NOT NULL,
 attributes jsonb NOT NULL CHECK(jsonb_typeof(attributes)='object'),
 valid_from date NOT NULL,
 valid_to date,
 CHECK(valid_to IS NULL OR valid_to>valid_from),
 UNIQUE(entity_type,business_key,valid_from)
);
CREATE UNIQUE INDEX dimension_version_current_idx ON analytics.dimension_version(entity_type,business_key) WHERE valid_to IS NULL;
CREATE INDEX dimension_version_lookup_idx ON analytics.dimension_version(entity_type,business_key,valid_from,valid_to);
CREATE VIEW analytics.dimension_observation AS
SELECT 'product'::text entity_type,product_key business_key,to_jsonb(p)-'product_key' attributes FROM analytics.dim_product p
UNION ALL SELECT 'supplier',supplier_key,to_jsonb(s)-'supplier_key' FROM analytics.dim_supplier s
UNION ALL SELECT 'location',location_key,to_jsonb(l)-'location_key' FROM analytics.dim_location l;
CREATE FUNCTION analytics.observe_dimensions(as_of date) RETURNS integer
LANGUAGE plpgsql AS $$
DECLARE changed integer;
BEGIN
 PERFORM pg_advisory_xact_lock(612008);
 IF as_of IS NULL THEN RAISE EXCEPTION 'Observation date required'; END IF;
 IF EXISTS(SELECT 1 FROM analytics.dimension_version WHERE valid_from>as_of) THEN RAISE EXCEPTION 'Backdated observation rejected'; END IF;
 IF EXISTS(SELECT 1 FROM analytics.dimension_version v LEFT JOIN analytics.dimension_observation o USING(entity_type,business_key) WHERE v.valid_to IS NULL AND o.business_key IS NULL) THEN RAISE EXCEPTION 'Missing master record; explicit retirement required'; END IF;
 IF EXISTS(SELECT 1 FROM analytics.dimension_version v JOIN analytics.dimension_observation o USING(entity_type,business_key) WHERE v.valid_to IS NULL AND v.valid_from=as_of AND v.attributes IS DISTINCT FROM o.attributes) THEN RAISE EXCEPTION 'Conflicting same-day observation'; END IF;
 UPDATE analytics.dimension_version v SET valid_to=as_of
 FROM analytics.dimension_observation o
 WHERE v.entity_type=o.entity_type AND v.business_key=o.business_key AND v.valid_to IS NULL AND v.attributes IS DISTINCT FROM o.attributes;
 INSERT INTO analytics.dimension_version(entity_type,business_key,attributes,valid_from)
 SELECT o.entity_type,o.business_key,o.attributes,as_of FROM analytics.dimension_observation o
 WHERE NOT EXISTS(SELECT 1 FROM analytics.dimension_version v WHERE v.entity_type=o.entity_type AND v.business_key=o.business_key AND v.valid_to IS NULL);
 GET DIAGNOSTICS changed=ROW_COUNT;
 RETURN changed;
END $$;
REVOKE EXECUTE ON FUNCTION analytics.observe_dimensions(date) FROM PUBLIC;
CREATE VIEW analytics.dimension_history_validation AS
WITH ordered AS (
 SELECT *,lag(valid_to) OVER(PARTITION BY entity_type,business_key ORDER BY valid_from) previous_end,
 row_number() OVER(PARTITION BY entity_type,business_key ORDER BY valid_from) rn
 FROM analytics.dimension_version
)
SELECT 'contiguous_versions' AS rule,NOT EXISTS(SELECT 1 FROM ordered WHERE rn>1 AND previous_end IS DISTINCT FROM valid_from) passed
UNION ALL SELECT 'one_current_per_key',NOT EXISTS(SELECT 1 FROM analytics.dimension_version GROUP BY entity_type,business_key HAVING count(*) FILTER(WHERE valid_to IS NULL)<>1)
UNION ALL SELECT 'current_matches_observation',NOT EXISTS(SELECT 1 FROM (SELECT * FROM analytics.dimension_version WHERE valid_to IS NULL) v FULL JOIN analytics.dimension_observation o USING(entity_type,business_key) WHERE v.version_key IS NULL OR o.business_key IS NULL OR v.attributes IS DISTINCT FROM o.attributes);
CREATE VIEW analytics.shipment_product_asof AS
SELECT f.*,v.version_key AS product_version_key,v.attributes AS product_attributes
FROM analytics.fact_shipment_line f LEFT JOIN analytics.dimension_version v
 ON v.entity_type='product' AND v.business_key=f.product_key AND f.shipment_date_key>=v.valid_from AND (v.valid_to IS NULL OR f.shipment_date_key<v.valid_to);
