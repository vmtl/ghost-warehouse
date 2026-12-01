# Ghost Warehouse ICQA Dashboard

The dashboard is backed by PostgreSQL views in `sql/012_icqa_dashboard.sql`.
Apply `sql/011_icqa_cycle_counts.sql` first, then `sql/012_icqa_dashboard.sql`
on an isolated development or replay database, not production.

## KPI definitions

- **Count accuracy %:** completed counts with exactly zero unit variance divided
  by all completed counts, multiplied by 100. A resolved discrepancy does not
  become an accurate count retroactively.
- **Pending counts:** assignments without an observed quantity.
- **Open investigations:** counted locations with a nonzero variance not resolved.
- **Shortage / overage locations:** completed counts below / above system balance.
- **Shortage / overage units:** total absolute shortage / overage quantities.
- **Trend:** daily counts, accuracy percentage, and discrepancy totals.

No physical counts have been observed in the simulation yet. A NULL accuracy
means there are zero completed counts; it must not be displayed as 100%.

## Queries for the dashboard

```sql
SELECT * FROM ghost.icqa_dashboard_summary;
SELECT * FROM ghost.icqa_daily_metrics ORDER BY operating_date;
SELECT * FROM ghost.icqa_open_investigations
ORDER BY counted_at DESC, cycle_count_id DESC;
```

The current simulator plans counts only; it does not fabricate observations.
Until a separate count submission process is exercised, the dashboard will
show planned assignments and no verified inventory accuracy metric.
