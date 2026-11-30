CREATE OR REPLACE VIEW reporting.financial_forecast AS
WITH base AS (SELECT count(*) training_days,max(operating_date) cutoff,avg(revenue) revenue,avg(cogs) cogs,avg(labor_cost) labor,avg(packaging_cost+freight_cost) variable_cost,avg(facility_cost) facility FROM (SELECT * FROM reporting.financial_pnl_daily ORDER BY operating_date DESC LIMIT 28) d)
SELECT cutoff,training_days,scenario,horizon_days,training_days>=14 AS sufficient_history,
round(revenue*factor*horizon_days,2) projected_revenue,
round(cogs*factor*horizon_days,2) projected_cogs,
round((labor+facility+variable_cost*factor)*horizon_days,2) projected_operating_expenses,
round(((revenue-cogs-variable_cost)*factor-labor-facility)*horizon_days,2) projected_operating_income
FROM base CROSS JOIN (VALUES ('pessimistic',0.8::numeric),('baseline',1::numeric),('optimistic',1.2::numeric)) s(scenario,factor)
CROSS JOIN (VALUES (7),(30)) h(horizon_days) WHERE training_days>0;
GRANT SELECT ON reporting.financial_forecast TO ghost_web_app,ghost_web_reader;