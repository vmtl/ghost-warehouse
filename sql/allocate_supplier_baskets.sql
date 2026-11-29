-- Supplier minimum is enforced at supplier basket level. Greedy, all-or-nothing baskets.
-- No operational writes. Input candidates must have positive costs and whole units.
CREATE OR REPLACE FUNCTION reporting.allocate_supplier_baskets(candidates jsonb, budget numeric)
RETURNS TABLE(supplier_id bigint, basket_cost numeric, accepted boolean, remaining_budget numeric)
LANGUAGE sql IMMUTABLE AS $$
WITH RECURSIVE items AS (
 SELECT * FROM jsonb_to_recordset(candidates) AS x(supplier_id bigint, priority integer, units integer, unit_cost numeric, minimum_order numeric)
), baskets AS (
 SELECT i.supplier_id, sum(i.units*i.unit_cost) AS cost, min(i.priority) AS priority,
 bool_and(coalesce(i.units>0 AND i.unit_cost>0 AND i.minimum_order>=0 AND i.priority>0,false)) AND count(*)=count(i.minimum_order) AND min(i.minimum_order)=max(i.minimum_order) AND sum(i.units*i.unit_cost)>=max(i.minimum_order) AS eligible
 FROM items i WHERE i.supplier_id IS NOT NULL GROUP BY i.supplier_id
), ranked AS (
 SELECT *,row_number() OVER(ORDER BY priority,supplier_id) AS rn FROM baskets
), alloc AS (
 SELECT 0::bigint AS rn, greatest(coalesce(budget,0),0) AS remaining,false AS accepted
 UNION ALL
 SELECT r.rn,a.remaining-CASE WHEN x.ok THEN r.cost ELSE 0 END,x.ok
 FROM alloc a JOIN ranked r ON r.rn=a.rn+1
 CROSS JOIN LATERAL (SELECT coalesce(r.eligible AND r.cost<=a.remaining,false) AS ok) x
)
SELECT r.supplier_id,r.cost,a.accepted,a.remaining FROM alloc a JOIN ranked r USING(rn) ORDER BY r.rn
$$;