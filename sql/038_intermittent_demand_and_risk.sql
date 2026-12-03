CREATE OR REPLACE VIEW analytics.intermittent_demand_forecasts AS
 WITH RECURSIVE series AS (
         SELECT demand_features.product_key,
            demand_features.date_key,
            demand_features.observation_number,
            (demand_features.target_units)::double precision AS y,
            demand_features.dataset_split,
            (demand_features.demand_mean14)::double precision AS moving_average
           FROM analytics.demand_features
        ), state AS (
         SELECT series.product_key,
            series.date_key,
            series.observation_number,
            series.y,
            series.dataset_split,
            series.moving_average,
            (0)::double precision AS z,
            (1)::double precision AS p,
            (0)::double precision AS probability,
            (0)::double precision AS tsb_size,
            1 AS gap,
            false AS initialized
           FROM series
          WHERE (series.observation_number = 1)
        UNION ALL
         SELECT n.product_key,
            n.date_key,
            n.observation_number,
            n.y,
            n.dataset_split,
            n.moving_average,
                CASE
                    WHEN (s.y > (0)::double precision) THEN
                    CASE
                        WHEN s.initialized THEN (((0.1)::double precision * s.y) + ((0.9)::double precision * s.z))
                        ELSE s.y
                    END
                    ELSE s.z
                END AS z,
                CASE
                    WHEN (s.y > (0)::double precision) THEN
                    CASE
                        WHEN s.initialized THEN (((0.1 * (s.gap)::numeric))::double precision + ((0.9)::double precision * s.p))
                        ELSE (s.gap)::double precision
                    END
                    ELSE s.p
                END AS p,
                CASE
                    WHEN s.initialized THEN (((0.1 * (
                    CASE
                        WHEN (s.y > (0)::double precision) THEN 1
                        ELSE 0
                    END)::numeric))::double precision + ((0.9)::double precision * s.probability))
                    WHEN (s.y > (0)::double precision) THEN ((1.0 / (s.gap)::numeric))::double precision
                    ELSE (0)::double precision
                END AS "case",
                CASE
                    WHEN (s.y > (0)::double precision) THEN
                    CASE
                        WHEN s.initialized THEN (((0.1)::double precision * s.y) + ((0.9)::double precision * s.tsb_size))
                        ELSE s.y
                    END
                    ELSE s.tsb_size
                END AS tsb_size,
                CASE
                    WHEN (s.y > (0)::double precision) THEN 1
                    ELSE (s.gap + 1)
                END AS "case",
            (s.initialized OR (s.y > (0)::double precision))
           FROM (state s
             JOIN series n ON (((n.product_key = s.product_key) AND (n.observation_number = (s.observation_number + 1)))))
        )
 SELECT product_key,
    date_key,
    dataset_split,
    y AS target_units,
    moving_average,
        CASE
            WHEN initialized THEN (z / p)
            ELSE (0)::double precision
        END AS croston,
        CASE
            WHEN initialized THEN (((0.95)::double precision * z) / p)
            ELSE (0)::double precision
        END AS sba,
    (probability * tsb_size) AS tsb
   FROM state;
CREATE OR REPLACE VIEW analytics.stockout_risk_daily AS
 WITH f AS (
         SELECT demand_features.date_key,
            demand_features.product_key,
            demand_features.target_units,
            demand_features.demand_lag1,
            demand_features.demand_lag7,
            demand_features.demand_mean7,
            demand_features.demand_mean14,
            demand_features.positive_days7,
            demand_features.prior_stock,
            demand_features.prior_receipts,
            demand_features.prior_shipments,
            demand_features.observation_number,
            demand_features.weekday,
            demand_features.dataset_split,
            stddev_samp(demand_features.target_units) OVER (PARTITION BY demand_features.product_key ORDER BY demand_features.date_key ROWS BETWEEN 14 PRECEDING AND 1 PRECEDING) AS demand_sd
           FROM analytics.demand_features
        )
 SELECT f.date_key,
    f.product_key,
    f.dataset_split,
    f.prior_stock,
    f.demand_mean14,
    f.demand_sd,
    (i.closing_units = 0) AS actual_zero_close,
        CASE
            WHEN (f.prior_stock = 0) THEN 'already_empty'::text
            WHEN ((f.prior_stock)::numeric <= f.demand_mean14) THEN 'high'::text
            WHEN ((f.prior_stock)::numeric <= (f.demand_mean14 + (1.645 * f.demand_sd))) THEN 'elevated'::text
            ELSE 'low'::text
        END AS risk_band,
    GREATEST((0)::numeric, ceil(((1.645 * f.demand_sd) * sqrt(7.0)))) AS illustrative_safety_stock_7d,
    GREATEST((0)::numeric, ceil((((7)::numeric * f.demand_mean14) + ((1.645 * f.demand_sd) * sqrt(7.0))))) AS illustrative_reorder_point_7d
   FROM (f
     JOIN analytics.fact_inventory_product_daily i USING (date_key, product_key))
  WHERE (f.observation_number > 14);