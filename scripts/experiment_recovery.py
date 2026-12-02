"""Fail-closed recovery preflight for the isolated December experiment."""
from datetime import date
from pathlib import Path
from replay_history import operating_dates
from audit_history import validate

START = date(2025, 12, 1)
END = date(2025, 12, 30)
SQL_DIR = Path(__file__).resolve().parents[1] / "sql"


def validate_dates(dates, requested_end):
    end = date.fromisoformat(requested_end) if isinstance(requested_end, str) else requested_end
    if end not in (START, END):
        raise ValueError("Unsupported experiment end date")
    expected = list(operating_dates(START, end))
    if dates != expected[:len(dates)]:
        raise ValueError("History is not a contiguous prefix of requested experiment")
    return dates[-1] if dates else None


def validate_checkpoint(conn, requested_end):
    """Caller owns a repeatable-read, read-only transaction."""
    def scalar(sql):
        return conn.execute(sql).fetchone()[0]
    dates = [row[0] for row in conn.execute(
        "SELECT operating_date FROM ghost.daily_operations ORDER BY operating_date").fetchall()]
    last = validate_dates(dates, requested_end)
    if last is None:
        for table in ("orders", "order_lines", "purchase_orders", "purchase_order_lines",
                      "inbound_receipts", "allocations", "pick_tasks", "fulfillment_events"):
            if scalar(f"SELECT count(*) FROM ghost.{table}") != 0:
                raise ValueError(f"Unexpected records in empty history: {table}")
        if scalar("SELECT count(*) FROM ghost.inventory_movements") != 2977:
            raise ValueError("Unexpected opening movements")
        if scalar("SELECT coalesce(sum(on_hand),0) FROM ghost.inventory_balance") != 19870:
            raise ValueError("Unexpected opening inventory")
        return None
    expected = set(dates)
    rows = conn.execute((SQL_DIR / "historical_reconciliation.sql").read_text()).fetchall()
    financial = conn.execute((SQL_DIR / "historical_financial_reconciliation.sql").read_text()).fetchall()
    if {day for day, _, _ in financial} != expected:
        raise ValueError("Financial audit does not cover checkpoint history")
    validate(rows + financial, expected)
    return last
