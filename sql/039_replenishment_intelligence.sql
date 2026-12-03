-- Decision support only. Current committed source close, never historical backtest.
CREATE VIEW analytics.replenishment_recommendations AS
WITH checkpoint AS (
 SELECT w.through_date AS as_of FROM analytics.etl_watermark w
 WHERE w.pipeline_name='dimensional_daily' AND w.through_date=(SELECT max(operating_date) FROM ghost.daily_operations)
), history AS (
 SELECT i.*,row_number() OVER(PARTITION BY product_key ORDER BY date_key DESC) AS rn
 FROM analytics.fact_inventory_product_daily i JOIN checkpoint c ON i.date_key<=c.as_of
), stats AS (
 SELECT product_key,count(*) AS observations,avg(ordered_units) AS daily_mean,stddev_samp(ordered_units) AS daily_sd
 FROM history WHERE rn<=14 GROUP BY product_key
), inbound AS (
 SELECT b.product_id,sum(b.quantity_outstanding) AS inbound_total,
 sum(b.quantity_outstanding) FILTER(WHERE po.expected_delivery_on<=c.as_of) AS overdue_units
 FROM ghost.purchase_line_balance b JOIN ghost.purchase_orders po USING(purchase_order_id) CROSS JOIN checkpoint c
 WHERE po.status IN ('OPEN','PARTIALLY_RECEIVED') GROUP BY b.product_id
), backlog AS (
 SELECT l.product_id,sum(l.quantity) AS backlog_units,sum(l.quantity*l.unit_price) AS backlog_order_value
 FROM ghost.order_lines l JOIN ghost.orders o USING(order_id) WHERE o.status IN ('NEW','BACKORDER') GROUP BY l.product_id
), base AS (
 SELECT c.as_of,p.product_id AS product_key,p.sku,p.product_name,s.supplier_code,s.supplier_id,s.lead_time_days AS calendar_lead_days,
 s.minimum_order_usd,p.unit_cost,r.reorder_point AS existing_reorder_point,
 h.closing_units AS on_hand,coalesce(i.inbound_total,0) AS outstanding_units,coalesce(i.overdue_units,0) AS overdue_units,
 coalesce(b.backlog_units,0) AS backlog_units,coalesce(b.backlog_order_value,0) AS backlog_order_value,
 t.daily_mean,t.daily_sd,t.observations,
 (SELECT count(*) FROM generate_series((c.as_of+1)::timestamp,(c.as_of+s.lead_time_days+CASE WHEN extract(isodow FROM c.as_of+s.lead_time_days)=7 THEN 1 ELSE 0 END)::timestamp,interval '1 day') d WHERE extract(isodow FROM d)<>7) AS lead_operating_days
 FROM checkpoint c JOIN history h ON h.rn=1 AND h.date_key=c.as_of
 JOIN ghost.products p ON p.product_id=h.product_key AND p.active
 JOIN ghost.product_suppliers ps ON ps.product_id=p.product_id AND ps.preferred
 JOIN ghost.suppliers s ON s.supplier_id=ps.supplier_id AND s.status='ACTIVE' AND s.lead_time_days>0
 JOIN ghost.reorder_targets r ON r.product_id=p.product_id
 JOIN stats t ON t.product_key=p.product_id AND t.observations=14
 LEFT JOIN inbound i ON i.product_id=p.product_id LEFT JOIN backlog b ON b.product_id=p.product_id
), timed AS (
 SELECT b.*,coalesce((SELECT sum(l.quantity_outstanding) FROM ghost.purchase_line_balance l JOIN ghost.purchase_orders po USING(purchase_order_id)
 WHERE l.product_id=b.product_key AND po.status IN ('OPEN','PARTIALLY_RECEIVED') AND po.expected_delivery_on>b.as_of
 AND po.expected_delivery_on<=b.as_of+b.calendar_lead_days+CASE WHEN extract(isodow FROM b.as_of+b.calendar_lead_days)=7 THEN 1 ELSE 0 END),0) AS inbound_within_lead
 FROM base b
), policy AS (
 SELECT *,ceil(1.645*daily_sd*sqrt(lead_operating_days::numeric)) AS safety_stock,
 ceil(daily_mean*lead_operating_days+1.645*daily_sd*sqrt(lead_operating_days::numeric)) AS proposed_reorder_point,
 on_hand+outstanding_units-backlog_units AS inventory_position,
 on_hand+inbound_within_lead-backlog_units AS timely_position
 FROM timed
), recommendation AS (
 SELECT *,greatest(0,proposed_reorder_point-inventory_position) AS proposed_order_units,
 greatest(0,ceil(daily_mean*lead_operating_days)-timely_position) AS modeled_lead_shortfall
 FROM policy
)
SELECT *,proposed_order_units*unit_cost AS proposed_purchase_value,
 CASE WHEN on_hand=0 AND backlog_units>0 THEN 'EMPTY_WITH_BACKLOG' WHEN timely_position<0 THEN 'COMMITMENT_SHORTFALL'
 WHEN modeled_lead_shortfall>0 THEN 'LEAD_TIME_RISK' WHEN proposed_order_units>0 THEN 'REORDER' ELSE 'MONITOR' END AS priority
FROM recommendation;
CREATE VIEW analytics.replenishment_supplier_summary AS
SELECT as_of,supplier_code,minimum_order_usd,count(*) FILTER(WHERE proposed_order_units>0) AS candidate_skus,
 sum(proposed_order_units) AS proposed_units,sum(proposed_purchase_value) AS proposed_value,
 CASE WHEN sum(proposed_order_units)=0 THEN 'NO_ORDER' WHEN sum(proposed_purchase_value)<minimum_order_usd THEN 'BELOW_MINIMUM' ELSE 'MEETS_MINIMUM' END AS minimum_order_status
FROM analytics.replenishment_recommendations GROUP BY 1,2,3;
CREATE VIEW analytics.replenishment_summary AS
SELECT as_of,count(*) AS products,count(*) FILTER(WHERE proposed_order_units>0) AS reorder_skus,
 count(*) FILTER(WHERE modeled_lead_shortfall>0) AS lead_risk_skus,
 count(*) FILTER(WHERE on_hand=0 AND backlog_units>0) AS empty_backlog_skus,
 sum(on_hand) AS on_hand,sum(outstanding_units) AS outstanding_units,sum(overdue_units) AS overdue_units,
 sum(backlog_units) AS backlog_units,sum(backlog_order_value) AS backlog_order_value,
 sum(proposed_order_units) AS proposed_units,sum(proposed_purchase_value) AS proposed_purchase_value,
 sum(modeled_lead_shortfall) AS modeled_shortfall_units
FROM analytics.replenishment_recommendations GROUP BY as_of;
GRANT SELECT ON analytics.replenishment_recommendations,analytics.replenishment_supplier_summary,analytics.replenishment_summary TO ghost_web_app;
