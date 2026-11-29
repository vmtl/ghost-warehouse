"""Persist baseline forecasts atomically. Run after completed-day simulation."""
import os
import psycopg
from psycopg.rows import dict_row
from forecast_baseline import forecast, VERSION, MIN_DAYS

def main():
    with psycopg.connect(os.environ["DATABASE_URL"], row_factory=dict_row) as conn:
        with conn.cursor() as cur:
            cur.execute("SET TRANSACTION ISOLATION LEVEL REPEATABLE READ")
            cur.execute("SELECT operating_date,new_orders,shipped_orders,closing_backlog FROM ghost.daily_operations ORDER BY operating_date")
            rows=cur.fetchall()
            if len(rows)<MIN_DAYS:
                print(f"Insufficient history: {len(rows)}/{MIN_DAYS} completed days")
                return
            cur.execute("SELECT sum(used_minutes)/NULLIF(sum(picked_orders),0) AS minutes FROM reporting.picking_capacity_daily")
            minutes=cur.fetchone()["minutes"]
            points=forecast(rows,float(minutes) if minutes is not None else None)
            cur.execute("""INSERT INTO predictive.forecast_runs(training_cutoff,model_version,training_days)
                VALUES (%s,%s,%s) ON CONFLICT(training_cutoff,model_version) DO NOTHING RETURNING run_id""",
                (rows[-1]["operating_date"],VERSION,len(rows)))
            run=cur.fetchone()
            if not run:
                print("Forecast vintage already exists")
                return
            cur.executemany("""INSERT INTO predictive.forecast_points(run_id,target_date,horizon,metric,estimate)
                VALUES (%s,%s,%s,%s,%s)""",[(run["run_id"],*p) for p in points])
            print(f"Stored {len(points)} forecast points")

if __name__=="__main__":
    main()
