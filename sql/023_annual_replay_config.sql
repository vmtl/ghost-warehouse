-- Apply only to a new dedicated annual replay branch, after strategy selection.
CREATE TABLE ghost.annual_replay_config (
 singleton boolean PRIMARY KEY DEFAULT true CHECK(singleton),
 opening_date date NOT NULL CHECK(opening_date=date '2025-12-01'),
 end_date date NOT NULL CHECK(end_date=date '2026-11-30'),
 seed bigint NOT NULL CHECK(seed=20251201),
 profile text NOT NULL CHECK(profile='seasonal-v1'),
 receiving_mode text NOT NULL CHECK(receiving_mode IN ('control','optimized'))
);
GRANT SELECT ON ghost.annual_replay_config TO historical_runner;
REVOKE INSERT,UPDATE,DELETE,TRUNCATE ON ghost.annual_replay_config FROM historical_runner;
-- Configuration row intentionally not inserted until the experiment decision.
