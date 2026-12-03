-- Fixed exploratory December holdout; no purchasing writes.
CREATE VIEW analytics.predictive_model_metrics AS
WITH predictions AS (
 SELECT model,date_key,product_key,target_units,prediction::numeric prediction FROM analytics.demand_baseline_predictions WHERE date_key BETWEEN date '2025-12-24' AND date '2025-12-30'
 UNION ALL SELECT 'pooled_linear_mean14',date_key,product_key,target_units,prediction::numeric FROM analytics.demand_linear_predictions WHERE date_key BETWEEN date '2025-12-24' AND date '2025-12-30'
 UNION ALL SELECT m.model,f.date_key,f.product_key,f.target_units::bigint,m.prediction::numeric FROM analytics.intermittent_demand_forecasts f CROSS JOIN LATERAL (VALUES ('croston',croston),('sba',sba),('tsb',tsb)) m(model,prediction) WHERE f.dataset_split='TEST' AND f.date_key BETWEEN date '2025-12-24' AND date '2025-12-30'
)
SELECT model,count(*) observations,sum(target_units) actual_units,round(sum(prediction),2) forecast_units,
 round(avg(abs(target_units-prediction)),4) mae,round(sqrt(avg(power(target_units-prediction,2))),4) rmse,
 round(100*sum(abs(target_units-prediction))/nullif(sum(target_units),0),2) wape_pct,
 round(100*sum(prediction-target_units)/nullif(sum(target_units),0),2) bias_pct
FROM predictions GROUP BY model;
CREATE VIEW analytics.predictive_risk_metrics AS
SELECT risk_band,count(*) observations,count(*) FILTER(WHERE actual_zero_close) zero_close,
 round(100.0*count(*) FILTER(WHERE actual_zero_close)/nullif(count(*),0),2) zero_close_pct
FROM analytics.stockout_risk_daily WHERE dataset_split='TEST' AND date_key BETWEEN date '2025-12-24' AND date '2025-12-30' GROUP BY risk_band;
CREATE VIEW analytics.predictive_demand_daily AS
SELECT date_key,sum(target_units) actual_units,round(sum(prediction),2) forecast_units FROM analytics.demand_baseline_predictions WHERE model='mean14' AND date_key BETWEEN date '2025-12-24' AND date '2025-12-30' GROUP BY date_key;
CREATE VIEW analytics.predictive_priority_summary AS
SELECT priority,count(*) products,sum(proposed_order_units) proposed_units,sum(proposed_purchase_value) proposed_value FROM analytics.replenishment_recommendations GROUP BY priority;
GRANT SELECT ON analytics.predictive_model_metrics,analytics.predictive_risk_metrics,analytics.predictive_demand_daily,analytics.predictive_priority_summary TO ghost_web_app;
