-- Preserve existing check names and bigint violation counts; append evaluation status.
-- Zero violations with NOT EVALUATED is not a successful reconciliation.
CREATE OR REPLACE VIEW reporting.integrity_checks AS
WITH d AS (
         SELECT daily_operations.operating_date,
            daily_operations.opening_inventory,
            daily_operations.opening_backlog,
            daily_operations.new_orders,
            daily_operations.shipped_orders,
            daily_operations.shipped_units,
            daily_operations.closing_backlog,
            daily_operations.closing_inventory,
            daily_operations.completed_at,
            daily_operations.units_received,
            daily_operations.units_deferred_receiving,
            daily_operations.purchase_orders_created,
            daily_operations.units_ordered,
            daily_operations.purchase_value,
            daily_operations.suppliers_deferred,
            lag(daily_operations.closing_inventory) OVER (ORDER BY daily_operations.operating_date) AS previous_inventory,
            lag(daily_operations.closing_backlog) OVER (ORDER BY daily_operations.operating_date) AS previous_backlog
           FROM ghost.daily_operations
        ), bounds AS (
         SELECT min(d.operating_date) AS first_day,
            max(d.operating_date) AS last_day
           FROM d
        ), missing AS (
         SELECT count(*) AS violations
           FROM bounds b
             CROSS JOIN LATERAL generate_series(b.first_day::timestamp without time zone, b.last_day::timestamp without time zone, '1 day'::interval) g(day)
          WHERE EXTRACT(isodow FROM g.day) <> 7::numeric AND NOT (EXISTS ( SELECT 1
                   FROM d
                  WHERE d.operating_date = g.day::date))
        ), latest AS (
    SELECT closing_inventory, closing_backlog FROM d
    WHERE completed_at IS NOT NULL ORDER BY operating_date DESC LIMIT 1
), checks AS (
SELECT 'Negative location balances'::text AS check_name,
    count(*) AS violations
   FROM ghost.inventory_balance
  WHERE inventory_balance.on_hand < 0::numeric
UNION ALL
 SELECT 'Daily inventory equation'::text AS check_name,
    count(*) AS violations
   FROM d
  WHERE (d.opening_inventory + d.units_received - d.shipped_units) <> d.closing_inventory
UNION ALL
 SELECT 'Daily backlog equation'::text AS check_name,
    count(*) AS violations
   FROM d
  WHERE (d.opening_backlog + d.new_orders - d.shipped_orders) <> d.closing_backlog
UNION ALL
 SELECT 'Inventory carry-forward'::text AS check_name,
    count(*) AS violations
   FROM d
  WHERE d.previous_inventory IS NOT NULL AND d.opening_inventory <> d.previous_inventory
UNION ALL
 SELECT 'Backlog carry-forward'::text AS check_name,
    count(*) AS violations
   FROM d
  WHERE d.previous_backlog IS NOT NULL AND d.opening_backlog <> d.previous_backlog
UNION ALL
 SELECT 'Duplicate operating dates'::text AS check_name,
    count(*) - count(DISTINCT d.operating_date) AS violations
   FROM d
UNION ALL
 SELECT 'Sunday operating dates'::text AS check_name,
    count(*) AS violations
   FROM d
  WHERE EXTRACT(isodow FROM d.operating_date) = 7::numeric
UNION ALL
 SELECT 'Missing internal operating dates'::text AS check_name,
    missing.violations
   FROM missing
UNION ALL
 SELECT 'Over-received purchase lines'::text AS check_name,
    count(*) AS violations
   FROM ghost.purchase_line_balance
  WHERE purchase_line_balance.quantity_received > purchase_line_balance.quantity_ordered
UNION ALL
SELECT 'Latest stock vs ledger', CASE
    WHEN NOT EXISTS (SELECT 1 FROM latest) THEN 0
    WHEN (SELECT closing_inventory FROM latest)::numeric =
         (SELECT COALESCE(sum(on_hand),0) FROM ghost.inventory_balance) THEN 0
    ELSE 1 END
UNION ALL
SELECT 'Latest backlog vs orders', CASE
    WHEN NOT EXISTS (SELECT 1 FROM latest) THEN 0
    WHEN (SELECT closing_backlog FROM latest) =
         (SELECT count(*) FROM ghost.orders WHERE status='BACKORDER') THEN 0
    ELSE 1 END
)
SELECT check_name, violations,
    CASE
        WHEN violations > 0 THEN 'FAIL'
        WHEN check_name IN ('Latest stock vs ledger','Latest backlog vs orders')
             AND NOT EXISTS (SELECT 1 FROM latest) THEN 'NOT EVALUATED'
        WHEN check_name IN ('Daily inventory equation','Daily backlog equation',
             'Duplicate operating dates','Sunday operating dates','Missing internal operating dates')
             AND NOT EXISTS (SELECT 1 FROM d) THEN 'NOT EVALUATED'
        WHEN check_name IN ('Inventory carry-forward','Backlog carry-forward')
             AND (SELECT count(*) FROM d) < 2 THEN 'NOT EVALUATED'
        ELSE 'PASS'
    END AS status
FROM checks;
