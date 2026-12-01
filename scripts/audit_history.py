"""Fail closed when historical reconciliation fails or expected days are missing."""
import argparse
import os
from datetime import date, timedelta
from pathlib import Path
import psycopg

def validate(rows, expected):
    observed = {day for day, _, _ in rows if day is not None}
    failures = [(day, name, status) for day, name, status in rows if status != "PASS"]
    if observed != expected or failures or not rows:
        raise ValueError(f"Audit failed: {failures}; missing dates={sorted(expected-observed)}; unexpected dates={sorted(observed-expected)}")
    return len(observed)

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--end", required=True, type=date.fromisoformat)
    args = parser.parse_args()
    start = date(2025, 12, 1)
    if not start <= args.end <= date(2025, 12, 30):
        parser.error("End date outside pilot")
    expected = {start + timedelta(days=i) for i in range((args.end-start).days+1)
                if (start + timedelta(days=i)).weekday() != 6}
    url = os.environ["HISTORICAL_DATABASE_URL"]
    if url == os.environ.get("DATABASE_URL"):
        raise RuntimeError("Historical and default database URLs must differ")
    sql = (Path(__file__).resolve().parents[1] / "sql/historical_reconciliation.sql").read_text()
    with psycopg.connect(url) as conn:
        conn.execute("SET TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY")
        rows = conn.execute(sql).fetchall()
        financial_sql = (Path(__file__).resolve().parents[1] / "sql/historical_financial_reconciliation.sql").read_text()
        financial_rows = conn.execute(financial_sql).fetchall()
        if {day for day, _, _ in financial_rows} != expected:
            raise ValueError("Financial audit dates do not match expected dates")
        rows.extend(financial_rows)
    count = validate(rows, expected)
    print(f"Audit passed: {len(rows)} checks across {count} operating days")

if __name__ == "__main__":
    main()
