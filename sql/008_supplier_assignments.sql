-- Synthetic sourcing baseline; run after migration 006 and pilot import.
BEGIN;
LOCK TABLE ghost.product_suppliers IN SHARE ROW EXCLUSIVE MODE;
CREATE UNIQUE INDEX IF NOT EXISTS uq_product_preferred_supplier
    ON ghost.product_suppliers(product_id) WHERE preferred;

WITH eligible AS (
    SELECT p.product_id, s.supplier_id,
           ROW_NUMBER() OVER (PARTITION BY p.product_id ORDER BY s.supplier_code) AS supplier_rank,
           COUNT(*) OVER (PARTITION BY p.product_id) AS supplier_count,
           p.sku, c.name AS category
    FROM ghost.products p
    JOIN ghost.brands b ON b.brand_id = p.brand_id
    JOIN ghost.categories c ON c.category_id = p.category_id
    JOIN ghost.suppliers s ON s.primary_manufacturer = b.name
    WHERE p.active AND s.status = 'ACTIVE'
      AND NOT EXISTS (
          SELECT 1 FROM ghost.product_suppliers ps
          WHERE ps.product_id = p.product_id AND ps.preferred
      )
)
INSERT INTO ghost.product_suppliers(product_id, supplier_id, preferred)
SELECT product_id, supplier_id, true
FROM eligible
WHERE supplier_rank = 1 + MOD(
    ('x' || SUBSTR(MD5(category || ':' || sku), 1, 8))::bit(32)::bigint,
    supplier_count
)
ON CONFLICT (product_id, supplier_id) DO UPDATE SET preferred = true;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM ghost.products p
        WHERE p.active AND NOT EXISTS (
            SELECT 1 FROM ghost.product_suppliers ps
            JOIN ghost.suppliers s USING (supplier_id)
            JOIN ghost.brands b ON b.brand_id = p.brand_id
            WHERE ps.product_id = p.product_id AND ps.preferred
              AND s.status = 'ACTIVE' AND s.primary_manufacturer = b.name
        )
    ) THEN
        RAISE EXCEPTION 'Active product missing a manufacturer-matched preferred supplier';
    END IF;
END $$;
COMMIT;
