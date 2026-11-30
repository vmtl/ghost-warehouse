"""Replay synthetic warehouse history on a dedicated historical database."""
import argparse
import os
from datetime import date, timedelta
import psycopg
from simulate_day import run

MONTH_FACTORS = (0.85, 0.90, 1.05, 1.10, 1.10, 1.05,
                 1.00, 1.00, 1.05, 1.10, 1.25, 1.35)
WEEKDAY_FACTORS = (1.10, 1.05, 1.00, 1.00, 1.05, 0.80)


def multiplier(day):
    if day.weekday() == 6:
        raise ValueError("Sunday is not an operating day")
    holiday = 0.35 if (day.month, day.day) in ((12, 25), (1, 1)) else 1.0
    return round(MONTH_FACTORS[day.month - 1] * WEEKDAY_FACTORS[day.weekday()] * holiday, 4)


def operating_dates(start, end):
    if start > end or start.weekday() == 6:
        raise ValueError("Invalid replay interval")
    day = start
    while day <= end:
        if day.weekday() != 6:
            yield day
        day += timedelta(days=1)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--start", required=True, type=date.fromisoformat)
    parser.add_argument("--end", required=True, type=date.fromisoformat)
    parser.add_argument("--seed", type=int, default=20251201)
    parser.add_argument("--preview", action="store_true")
    args = parser.parse_args()
    days = list(operating_dates(args.start, args.end))
    if args.preview:
        for day in days:
            print(day, multiplier(day))
        return
    # Explicit separate URL; never fall back to production DATABASE_URL.
    url = os.environ["HISTORICAL_DATABASE_URL"]
    if url == os.environ.get("DATABASE_URL"):
        raise RuntimeError("Historical and default database URLs must differ")
    with psycopg.connect(url) as conn:
        if conn.execute("SELECT 1 FROM ghost.pilot_imports LIMIT 1").fetchone():
            raise RuntimeError("Production pilot detected")
        conn.execute("""CREATE TABLE IF NOT EXISTS ghost.historical_scenario (
            singleton boolean PRIMARY KEY CHECK (singleton),
            opening_date date NOT NULL, seed bigint NOT NULL,
            profile text NOT NULL)""")
        conn.execute("""INSERT INTO ghost.historical_scenario VALUES (true,%s,%s,'seasonal-v1')
            ON CONFLICT DO NOTHING""", (args.start,args.seed))
        if conn.execute("SELECT opening_date,seed,profile FROM ghost.historical_scenario").fetchone() != (args.start,args.seed,"seasonal-v1"):
            raise RuntimeError("Scenario configuration mismatch")
    os.environ["DATABASE_URL"] = url
    for day in days:
        print(run(day, historical_opening=args.start, scenario_seed=args.seed,
                  demand_multiplier=multiplier(day)), flush=True)


if __name__ == "__main__":
    main()
