-- Compare persisted shipment lines and modeled expenses to reporting views.
WITH shipped AS (
 SELECT (e.occurred_at AT TIME ZONE 'America/Chicago')::date AS day,
 count(DISTINCT o.order_id) AS orders, sum(l.quantity) AS units,
 sum(l.quantity*l.unit_price) AS revenue, sum(l.quantity*p.unit_cost) AS cogs
 FROM ghost.fulfillment_events e JOIN ghost.orders o USING(order_id)
 JOIN ghost.order_lines l USING(order_id) JOIN ghost.products p USING(product_id)
 WHERE e.event_type='SHIPPED' AND o.status='SHIPPED' AND o.currency='USD' GROUP BY 1
), labor AS (
 SELECT sum(hourly_rate_usd*extract(epoch FROM (shift_end-shift_start+CASE WHEN shift_end<shift_start THEN interval '24 hours' ELSE interval '0 hours' END))/3600) AS wages
 FROM ghost.employees WHERE status='ACTIVE'
), facility AS (SELECT sum(square_feet) AS sqft FROM ghost.facilities)
SELECT d.operating_date,v.name AS check_name,CASE WHEN v.ok IS TRUE THEN 'PASS' ELSE 'FAIL' END AS status
FROM ghost.daily_operations d LEFT JOIN shipped s ON s.day=d.operating_date
LEFT JOIN reporting.financial_pnl_daily p USING(operating_date)
LEFT JOIN ghost.financial_assumptions a ON a.singleton
CROSS JOIN labor l CROSS JOIN facility f
CROSS JOIN LATERAL (VALUES
 ('financial_shipped_orders',d.shipped_orders=coalesce(s.orders,0) AND p.shipped_orders=d.shipped_orders),
 ('financial_shipped_units',d.shipped_units=coalesce(s.units,0)),
 ('financial_revenue',p.revenue=coalesce(s.revenue,0)),
 ('financial_cogs',p.cogs=coalesce(s.cogs,0)),
 ('financial_gross_profit',p.gross_profit=coalesce(s.revenue,0)-coalesce(s.cogs,0)),
 ('financial_labor',p.labor_cost=round(l.wages*(1+a.payroll_burden_pct/100),2)),
 ('financial_packaging',p.packaging_cost=d.shipped_orders*a.packaging_per_order),
 ('financial_freight',p.freight_cost=d.shipped_orders*a.freight_per_order),
 ('financial_facility',p.facility_cost=round(f.sqft*a.facility_annual_per_sqft/365,2)),
 ('financial_operating_income',p.modeled_operating_income=coalesce(s.revenue,0)-coalesce(s.cogs,0)-round(l.wages*(1+a.payroll_burden_pct/100),2)-d.shipped_orders*(a.packaging_per_order+a.freight_per_order)-round(f.sqft*a.facility_annual_per_sqft/365,2))
) v(name,ok)
ORDER BY d.operating_date,v.name;
