-- Illustrative simulation assumptions, not observed expenses. Carrying cost is separate to avoid double counting facility costs.
CREATE TABLE IF NOT EXISTS ghost.financial_assumptions (
 singleton boolean PRIMARY KEY DEFAULT true CHECK(singleton),
 payroll_burden_pct numeric NOT NULL CHECK(payroll_burden_pct BETWEEN 0 AND 100),
 packaging_per_order numeric NOT NULL CHECK(packaging_per_order>=0),
 freight_per_order numeric NOT NULL CHECK(freight_per_order>=0),
 facility_annual_per_sqft numeric NOT NULL CHECK(facility_annual_per_sqft>=0),
 carrying_annual_pct numeric NOT NULL CHECK(carrying_annual_pct BETWEEN 0 AND 100)
);

INSERT INTO ghost.financial_assumptions VALUES(true,20,2.50,15,12,20) ON CONFLICT(singleton) DO NOTHING;

CREATE OR REPLACE VIEW reporting.financial_labor_schedule AS
SELECT department,count(*) AS employees,sum(extract(epoch FROM (shift_end-shift_start+CASE WHEN shift_end<shift_start THEN interval '24 hours' ELSE interval '0 hours' END))/3600) AS scheduled_hours,
sum(hourly_rate_usd*extract(epoch FROM (shift_end-shift_start+CASE WHEN shift_end<shift_start THEN interval '24 hours' ELSE interval '0 hours' END))/3600) AS scheduled_wages
FROM ghost.employees WHERE status='ACTIVE' GROUP BY department;

CREATE OR REPLACE VIEW reporting.financial_pnl_daily AS
WITH labor AS (SELECT sum(scheduled_wages) wages FROM reporting.financial_labor_schedule), facility AS (SELECT sum(square_feet) sqft FROM ghost.facilities), costs AS (
SELECT d.operating_date,coalesce(s.shipment_revenue,0) revenue,coalesce(s.estimated_cogs,0) cogs,
coalesce(s.shipped_orders,0) shipped_orders,
round(l.wages*(1+a.payroll_burden_pct/100),2) labor_cost,
coalesce(s.shipped_orders,0)*a.packaging_per_order packaging_cost,
coalesce(s.shipped_orders,0)*a.freight_per_order freight_cost,
round(f.sqft*a.facility_annual_per_sqft/365,2) facility_cost
FROM ghost.daily_operations d LEFT JOIN reporting.financial_sales_daily s USING(operating_date) CROSS JOIN labor l CROSS JOIN facility f CROSS JOIN ghost.financial_assumptions a WHERE d.completed_at IS NOT NULL)
SELECT *,revenue-cogs gross_profit,revenue-cogs-packaging_cost-freight_cost contribution_margin,revenue-cogs-labor_cost-packaging_cost-freight_cost-facility_cost modeled_operating_income FROM costs;

CREATE OR REPLACE VIEW reporting.financial_carrying_cost AS SELECT sum(p.inventory_value) inventory_value,a.carrying_annual_pct,round(sum(p.inventory_value)*a.carrying_annual_pct/100,2) annualized_carrying_cost FROM reporting.financial_product p CROSS JOIN ghost.financial_assumptions a GROUP BY a.carrying_annual_pct;

GRANT SELECT ON reporting.financial_labor_schedule,reporting.financial_pnl_daily,reporting.financial_carrying_cost TO ghost_web_app,ghost_web_reader;
