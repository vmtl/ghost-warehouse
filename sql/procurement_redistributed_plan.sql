-- Advisory greedy supplier-group allocation; rejected baskets do not consume funds.
-- Safety buffer omitted below seven completed operating days.
CREATE OR REPLACE FUNCTION reporting.procurement_redistributed_plan(budget numeric,demand_factor numeric,receipt_fraction numeric,safety_days numeric) RETURNS TABLE(sku text,supplier_id bigint,requested_units numeric,allocated_units numeric,unit_cost numeric) LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO pg_catalog, pg_temp AS $$
WITH RECURSIVE inbound AS (SELECT l.product_id,sum(l.quantity_outstanding) units FROM ghost.purchase_line_balance l JOIN ghost.purchase_orders o USING(purchase_order_id) JOIN ghost.products p ON p.product_id=l.product_id JOIN reporting.inventory_risk_scenario r ON r.sku=p.sku WHERE o.status='OPEN' AND o.expected_delivery_on>r.as_of_date AND l.quantity_outstanding>0 GROUP BY 1), candidates AS (SELECT r.sku,s.supplier_id,s.minimum_order_usd,p.unit_cost,greatest(ceil(r.outstanding*demand_factor+CASE WHEN r.training_days>=7 THEN coalesce(r.daily_demand,0)*safety_days ELSE 0 END-r.on_hand-floor(coalesce(i.units,0)*receipt_fraction)),0) units,greatest(r.outstanding-r.on_hand,0) urgency FROM reporting.inventory_risk_scenario r JOIN ghost.products p USING(sku) LEFT JOIN inbound i USING(product_id) JOIN LATERAL (SELECT s.* FROM ghost.product_suppliers ps JOIN ghost.suppliers s USING(supplier_id) WHERE ps.product_id=p.product_id AND s.status='ACTIVE' AND s.currency='USD' ORDER BY ps.preferred DESC NULLS LAST,s.lead_time_days NULLS LAST,s.supplier_id LIMIT 1) s ON true WHERE p.unit_cost>0 AND s.minimum_order_usd>=0 AND safety_days>=0 AND budget>=0 AND demand_factor>=0 AND receipt_fraction BETWEEN 0 AND 1), groups AS (SELECT supplier_id,max(urgency) urgency,max(minimum_order_usd) minimum_order FROM candidates WHERE units>0 GROUP BY 1),
ranked AS (SELECT *,row_number() OVER(ORDER BY urgency DESC,supplier_id) rn FROM groups),
alloc AS (
 SELECT 0::bigint rn,budget remaining,'{}'::jsonb quantities
 UNION ALL
 SELECT r.rn,a.remaining-CASE WHEN b.spend>=r.minimum_order THEN b.spend ELSE 0 END,
 CASE WHEN b.spend>=r.minimum_order THEN b.quantities ELSE '{}'::jsonb END
 FROM alloc a JOIN ranked r ON r.rn=a.rn+1
 CROSS JOIN LATERAL (
 WITH RECURSIVE lines AS (SELECT *,row_number() OVER(ORDER BY urgency DESC,sku) n FROM candidates WHERE supplier_id=r.supplier_id AND units>0),
 step AS (SELECT 0::bigint n,a.remaining left_budget,0::numeric qty UNION ALL SELECT l.n,s.left_budget-x.qty*l.unit_cost,x.qty FROM step s JOIN lines l ON l.n=s.n+1 CROSS JOIN LATERAL (SELECT least(l.units,floor(s.left_budget/l.unit_cost)) qty) x)
 SELECT a.remaining-min(s.left_budget) spend,coalesce(jsonb_object_agg(l.sku,s.qty) FILTER(WHERE l.sku IS NOT NULL),'{}'::jsonb) quantities FROM step s LEFT JOIN lines l USING(n)
 ) b
)
SELECT c.sku::text,c.supplier_id,c.units,coalesce((a.quantities->>c.sku)::numeric,0),c.unit_cost FROM candidates c JOIN ranked r USING(supplier_id) JOIN alloc a USING(rn) WHERE c.units>0
$$;
REVOKE ALL ON FUNCTION reporting.procurement_redistributed_plan(numeric,numeric,numeric,numeric) FROM PUBLIC;

GRANT EXECUTE ON FUNCTION reporting.procurement_redistributed_plan(numeric,numeric,numeric,numeric) TO ghost_web_app;
