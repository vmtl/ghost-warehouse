-- Synthetic portfolio rehearsal only. Run on a fresh isolated branch with ghost source tables.
-- Results depend on source inventory snapshot; not a production migration.
BEGIN;
CREATE SCHEMA IF NOT EXISTS simulation;
CREATE TABLE simulation.capacity_audit_baseline (location_id bigint PRIMARY KEY, location_code text NOT NULL, storage_type text, simulated_physical_height_cm numeric NOT NULL CHECK (simulated_physical_height_cm > 0), configured_height_cm numeric NOT NULL CHECK (configured_height_cm > 0), scenario_id text NOT NULL DEFAULT 'capacity-audit-v1', provenance text NOT NULL DEFAULT 'synthetic_calibrated' CHECK (provenance = 'synthetic_calibrated'));
INSERT INTO simulation.capacity_audit_baseline (location_id,location_code,storage_type,simulated_physical_height_cm,configured_height_cm) SELECT location_id,location_code,storage_type,height_cm,height_cm + CASE WHEN mod(location_id,100)<87 THEN 2.54*(5+mod(location_id,13)) ELSE 0 END FROM ghost.locations;
CREATE VIEW simulation.capacity_audit_results AS
 SELECT b.location_id,
    b.location_code,
    b.storage_type,
    b.simulated_physical_height_cm,
    b.configured_height_cm,
    b.scenario_id,
    b.provenance,
    b.simulated_physical_height_cm AS corrected_height_cm,
    (b.configured_height_cm - b.simulated_physical_height_cm) AS height_error_cm,
    (((l.length_cm * l.width_cm) * b.configured_height_cm) / (1000000)::numeric) AS reported_volume_m3,
    (((l.length_cm * l.width_cm) * b.simulated_physical_height_cm) / (1000000)::numeric) AS corrected_volume_m3
   FROM (simulation.capacity_audit_baseline b
     JOIN ghost.locations l USING (location_id));

CREATE VIEW simulation.capacity_utilization_comparison AS
 WITH v AS (
         SELECT i.location_id,
            sum(((((i.on_hand * p.package_length_cm) * p.package_width_cm) * p.package_height_cm) / (1000000)::numeric)) AS occupied_m3
           FROM (ghost.inventory_balance i
             JOIN ghost.products p USING (product_id))
          GROUP BY i.location_id
        )
 SELECT a.location_id,
    a.location_code,
    a.storage_type,
    a.reported_volume_m3,
    a.corrected_volume_m3,
    COALESCE(v.occupied_m3, (0)::numeric) AS occupied_m3,
    (((100)::numeric * COALESCE(v.occupied_m3, (0)::numeric)) / NULLIF(a.reported_volume_m3, (0)::numeric)) AS reported_utilization_pct,
    (((100)::numeric * COALESCE(v.occupied_m3, (0)::numeric)) / NULLIF(a.corrected_volume_m3, (0)::numeric)) AS corrected_utilization_pct
   FROM (simulation.capacity_audit_results a
     LEFT JOIN v USING (location_id));

CREATE VIEW simulation.annual_loss_scenario AS
 WITH candidates AS (
         SELECT c.location_id,
            i.product_id,
            p.unit_cost,
            c.corrected_utilization_pct,
            c.reported_utilization_pct,
            row_number() OVER (ORDER BY c.location_id, i.product_id) AS n
           FROM ((simulation.capacity_utilization_comparison c
             JOIN ghost.inventory_balance i USING (location_id))
             JOIN ghost.products p USING (product_id))
          WHERE ((i.on_hand > (0)::numeric) AND (p.unit_cost > (0)::numeric))
        ), events AS (
         SELECT candidates.n AS event_id,
            ('2025-01-01'::date + (mod((candidates.n * 37), (365)::bigint))::integer) AS event_date,
            candidates.location_id,
            candidates.product_id,
                CASE
                    WHEN ((candidates.corrected_utilization_pct > (100)::numeric) AND (mod(candidates.n, (5)::bigint) < 3)) THEN 'capacity_related_damage'::text
                    WHEN (mod(candidates.n, (5)::bigint) < 2) THEN 'inventory_discrepancy'::text
                    ELSE 'handling_damage'::text
                END AS scenario_cause,
            candidates.unit_cost AS raw_weight
           FROM candidates
          WHERE (mod(candidates.n, (3)::bigint) = 0)
        ), weighted AS (
         SELECT events.event_id,
            events.event_date,
            events.location_id,
            events.product_id,
            events.scenario_cause,
            events.raw_weight,
            round((((205000)::numeric * events.raw_weight) / sum(events.raw_weight) OVER ()), 2) AS allocated
           FROM events
        )
 SELECT event_id,
    event_date,
    location_id,
    product_id,
    scenario_cause,
    (allocated +
        CASE
            WHEN (event_id = min(event_id) OVER ()) THEN ((205000)::numeric - sum(allocated) OVER ())
            ELSE (0)::numeric
        END) AS modeled_loss_usd,
    'synthetic_calibrated_205000'::text AS provenance
   FROM weighted;

CREATE VIEW simulation.loss_mitigation_scenarios AS
 WITH assumptions(scenario, capacity_rate, handling_rate, discrepancy_rate) AS (
         VALUES ('conservative'::text,0.30,0.10,0.10), ('base'::text,0.60,0.25,0.30), ('optimistic'::text,0.90,0.40,0.50)
        )
 SELECT a.scenario,
    e.scenario_cause,
    count(*) AS events,
    sum(e.modeled_loss_usd) AS baseline_usd,
        CASE e.scenario_cause
            WHEN 'capacity_related_damage'::text THEN a.capacity_rate
            WHEN 'handling_damage'::text THEN a.handling_rate
            ELSE a.discrepancy_rate
        END AS assumed_prevention_rate,
    round((sum(e.modeled_loss_usd) *
        CASE e.scenario_cause
            WHEN 'capacity_related_damage'::text THEN a.capacity_rate
            WHEN 'handling_damage'::text THEN a.handling_rate
            ELSE a.discrepancy_rate
        END), 2) AS modeled_avoided_usd
   FROM (simulation.annual_loss_scenario e
     CROSS JOIN assumptions a)
  GROUP BY a.scenario, e.scenario_cause, a.capacity_rate, a.handling_rate, a.discrepancy_rate;

CREATE VIEW simulation.loss_mitigation_roi AS
 WITH costs AS (
         SELECT 6766.31 AS relocation,
            (4000)::numeric AS handling_training,
            (2000)::numeric AS cycle_count_setup,
            (12000)::numeric AS annual_recurring
        ), benefits AS (
         SELECT loss_mitigation_scenarios.scenario,
            sum(loss_mitigation_scenarios.modeled_avoided_usd) AS gross_avoided
           FROM simulation.loss_mitigation_scenarios
          GROUP BY loss_mitigation_scenarios.scenario
        )
 SELECT benefits.scenario,
    benefits.gross_avoided,
    costs.relocation,
    costs.handling_training,
    costs.cycle_count_setup,
    costs.annual_recurring,
    (((costs.relocation + costs.handling_training) + costs.cycle_count_setup) + costs.annual_recurring) AS first_year_cost,
    ((((benefits.gross_avoided - costs.relocation) - costs.handling_training) - costs.cycle_count_setup) - costs.annual_recurring) AS first_year_net,
    round((((100)::numeric * ((((benefits.gross_avoided - costs.relocation) - costs.handling_training) - costs.cycle_count_setup) - costs.annual_recurring)) / (((costs.relocation + costs.handling_training) + costs.cycle_count_setup) + costs.annual_recurring)), 2) AS first_year_roi_pct,
    round((((12)::numeric * ((costs.relocation + costs.handling_training) + costs.cycle_count_setup)) / NULLIF((benefits.gross_avoided - costs.annual_recurring), (0)::numeric)), 2) AS simple_payback_months
   FROM (benefits
     CROSS JOIN costs);

COMMIT;
-- Verification: historical snapshot expected 8000 locations, 740 events, $205000 exposure.
SELECT count(*) FROM simulation.capacity_audit_baseline;
SELECT count(*),sum(modeled_loss_usd) FROM simulation.annual_loss_scenario;
SELECT * FROM simulation.loss_mitigation_roi ORDER BY scenario;
