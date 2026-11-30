-- Illustrative equipment speeds and handling times; loaded travel only.
CREATE OR REPLACE VIEW reporting.relocation_financial_comparison AS
 WITH plans AS MATERIALIZED (
         SELECT 'greedy'::text AS algorithm,
            p.source_location_id,
            p.destination_location_id,
            p.sku,
            p.quantity
           FROM reporting.plan_storage_relocation() p(source_location_id, destination_location_id, sku, quantity)
        UNION ALL
         SELECT 'optimized'::text,
            p.source_location_id,
            p.destination_location_id,
            p.sku,
            p.quantity
           FROM reporting.plan_storage_relocation_optimized() p(source_location_id, destination_location_id, sku, quantity)
        UNION ALL
         SELECT 'generalized'::text,
            p.source_location_id,
            p.destination_location_id,
            p.sku,
            p.quantity
           FROM reporting.plan_storage_relocation_general() p(source_location_id, destination_location_id, sku, quantity)
        UNION ALL
         SELECT 'distance_aware'::text,
            p.source_location_id,
            p.destination_location_id,
            p.sku,
            p.quantity
           FROM reporting.plan_storage_relocation_distance() p(source_location_id, destination_location_id, sku, quantity)
        ), rates AS (
         SELECT avg(employees.hourly_rate_usd) AS wage,
            count(*) AS operators
           FROM ghost.employees
          WHERE employees.status = 'ACTIVE'::text AND employees.department = 'Putaway & Replenishment'::text
        ), tasks AS (
         SELECT p.algorithm,
            p.source_location_id,
            p.destination_location_id,
            p.sku,
            p.quantity,
            reporting.relocation_distance(s.x, s.y, s.corridor, d.x, d.y, d.corridor) AS feet,
                CASE
                    WHEN s.access_method = 'FORKLIFT'::text OR d.access_method = 'FORKLIFT'::text THEN 'forklift'::text
                    ELSE 'other'::text
                END AS equipment
           FROM plans p
             LEFT JOIN reporting.relocation_coordinates s ON s.location_id = p.source_location_id
             LEFT JOIN reporting.relocation_coordinates d ON d.location_id = p.destination_location_id
        ), totals AS (
         SELECT tasks.algorithm,
            count(*) AS tasks,
            sum(tasks.quantity) AS units,
            sum(tasks.feet) AS distance_ft,
            count(*) FILTER (WHERE tasks.feet IS NULL) AS missing_routes,
            count(*) FILTER (WHERE tasks.equipment = 'forklift'::text) AS forklift_tasks,
            sum(tasks.feet::numeric /
                CASE
                    WHEN tasks.equipment = 'forklift'::text THEN 300.0
                    ELSE 240.0
                END) / 60::numeric AS travel_hours,
            sum(
                CASE
                    WHEN tasks.equipment = 'forklift'::text THEN 4.0
                    ELSE 2.0
                END) / 60::numeric AS handling_hours
           FROM tasks
          GROUP BY tasks.algorithm
        )
 SELECT t.algorithm,
    t.tasks,
    t.units,
    t.distance_ft,
    t.missing_routes,
    t.forklift_tasks,
    r.operators,
    r.wage,
    a.payroll_burden_pct,
    round(t.travel_hours, 2) AS travel_hours,
    round(t.handling_hours, 2) AS handling_hours,
    round(t.travel_hours + t.handling_hours, 2) AS labor_hours,
        CASE
            WHEN t.missing_routes = 0 THEN round((t.travel_hours + t.handling_hours) * r.wage * (1::numeric + a.payroll_burden_pct / 100::numeric), 2)
            ELSE NULL::numeric
        END AS labor_cost,
        CASE
            WHEN t.missing_routes = 0 THEN round((t.travel_hours + t.handling_hours) * r.wage * (1::numeric + a.payroll_burden_pct / 100::numeric) / NULLIF(t.units, 0::numeric), 4)
            ELSE NULL::numeric
        END AS cost_per_unit
   FROM totals t
     CROSS JOIN rates r
     CROSS JOIN ghost.financial_assumptions a;
GRANT SELECT ON reporting.relocation_financial_comparison TO ghost_web_app,ghost_web_reader;