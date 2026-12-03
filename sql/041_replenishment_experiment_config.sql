-- Apply only to a newly provisioned replenishment experiment database.
CREATE TABLE ghost.replenishment_experiment_config (
 singleton boolean PRIMARY KEY DEFAULT true CHECK(singleton),
 mode text NOT NULL CHECK(mode IN ('static','predictive'))
);
GRANT SELECT ON ghost.replenishment_experiment_config TO historical_runner;
REVOKE INSERT,UPDATE,DELETE,TRUNCATE ON ghost.replenishment_experiment_config FROM historical_runner;
-- Owner must insert one verified mode row before the runner can execute.
