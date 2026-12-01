# Picking productivity analytics

This is a separate analytics workstream from ICQA. Migration: `sql/013_pick_productivity.sql`.

## Daily workforce metrics

- Completed pick tasks per picker and day
- Estimated picking minutes and route distance in feet
- Tasks per **estimated** picking hour
- Number of active pickers with completed tasks

## Interpretation and limitations

The simulated pick duration is a modeled estimate, **not** time-clock or actual labor hours.
Consequently tasks per estimated picking hour is not a verified employee performance score.
Workers with no completed tasks are absent from the view; active_pickers is the count of
pickers with completed tasks, not scheduled staffing. The view intentionally does not
claim actual labor utilization, payroll expense, or observed worker efficiency.

## Query

```sql
SELECT * FROM ghost.pick_productivity_summary ORDER BY operating_date;
SELECT * FROM ghost.pick_productivity_daily ORDER BY operating_date, employee_id;
```

These views are defined in GitHub but have not yet been applied to a database or tested
against a completed simulation.
