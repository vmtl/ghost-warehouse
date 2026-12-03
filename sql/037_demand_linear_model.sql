-- Exploratory pooled linear regression; fit on TRAIN only, never on TEST.
CREATE VIEW analytics.demand_linear_coefficients AS
SELECT count(*) training_rows,regr_intercept(target_units::double precision,demand_mean14::double precision) intercept,
 regr_slope(target_units::double precision,demand_mean14::double precision) slope,
 regr_r2(target_units::double precision,demand_mean14::double precision) training_r2
FROM analytics.demand_features WHERE dataset_split='TRAIN';
CREATE VIEW analytics.demand_linear_predictions AS
SELECT f.date_key,f.product_key,f.target_units,greatest(0,c.intercept+c.slope*f.demand_mean14::double precision) prediction
FROM analytics.demand_features f CROSS JOIN analytics.demand_linear_coefficients c
WHERE f.dataset_split='TEST' AND c.slope IS NOT NULL AND c.intercept IS NOT NULL;
CREATE VIEW analytics.demand_linear_metrics AS
SELECT 'pooled_linear_mean14'::text model,count(*) observations,sum(target_units) actual_units,
 round(sum(prediction)::numeric,2) forecast_units,round(avg(abs(target_units-prediction))::numeric,4) mae,
 round(sqrt(avg(power(target_units-prediction,2)))::numeric,4) rmse,
 round((100*sum(abs(target_units-prediction))/nullif(sum(target_units),0))::numeric,2) wape_pct,
 round((100*sum(prediction-target_units)/nullif(sum(target_units),0))::numeric,2) bias_pct
FROM analytics.demand_linear_predictions;
