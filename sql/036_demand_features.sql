-- Point-in-time features for next operating-day demand, excluding target-day outcomes.
CREATE VIEW analytics.demand_features AS
WITH history AS (
 SELECT date_key,product_key,ordered_units AS target_units,
 lag(ordered_units,1) OVER w AS demand_lag1,
 lag(ordered_units,7) OVER w AS demand_lag7,
 avg(ordered_units) OVER (PARTITION BY product_key ORDER BY date_key ROWS BETWEEN 7 PRECEDING AND 1 PRECEDING) AS demand_mean7,
 avg(ordered_units) OVER (PARTITION BY product_key ORDER BY date_key ROWS BETWEEN 14 PRECEDING AND 1 PRECEDING) AS demand_mean14,
 count(*) FILTER(WHERE ordered_units>0) OVER (PARTITION BY product_key ORDER BY date_key ROWS BETWEEN 7 PRECEDING AND 1 PRECEDING) AS positive_days7,
 lag(closing_units) OVER w AS prior_stock,
 lag(received_units) OVER w AS prior_receipts,
 lag(shipped_units) OVER w AS prior_shipments,
 row_number() OVER w AS observation_number
 FROM analytics.fact_inventory_product_daily
 WINDOW w AS (PARTITION BY product_key ORDER BY date_key)
)
SELECT h.*,extract(isodow FROM date_key)::integer AS weekday,
 CASE WHEN observation_number<=14 THEN 'WARMUP' WHEN date_key<=date '2025-12-23' THEN 'TRAIN' ELSE 'TEST' END AS dataset_split
FROM history h;
CREATE VIEW analytics.demand_baseline_predictions AS
SELECT date_key,product_key,target_units,dataset_split,m.model,m.prediction
FROM analytics.demand_features
CROSS JOIN LATERAL (VALUES ('zero',0::numeric),('last_operating_day',demand_lag1::numeric),('lag7_operating_days',demand_lag7::numeric),('mean7',demand_mean7),('mean14',demand_mean14)) m(model,prediction)
WHERE dataset_split='TEST' AND prediction IS NOT NULL;
CREATE VIEW analytics.demand_baseline_metrics AS
SELECT model,count(*) observations,sum(target_units) actual_units,round(sum(prediction),2) forecast_units,
 round(avg(abs(target_units-prediction)),4) mae,
 round(sqrt(avg(power(target_units-prediction,2))),4) rmse,
 round(100*sum(abs(target_units-prediction))/nullif(sum(target_units),0),2) wape_pct,
 round(100*sum(prediction-target_units)/nullif(sum(target_units),0),2) bias_pct
FROM analytics.demand_baseline_predictions GROUP BY model;
