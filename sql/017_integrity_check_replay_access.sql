-- Allow the restricted historical replay role to read reconciliation results.
-- Apply only to isolated replay/test databases after reviewing role ownership.
GRANT SELECT ON reporting.integrity_checks TO historical_runner;
