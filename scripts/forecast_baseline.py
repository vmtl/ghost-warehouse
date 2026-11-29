"""Deterministic baseline scenarios; no future simulation inputs."""
from datetime import date, timedelta
from statistics import mean

MIN_DAYS = 7
VERSION = "mean-v1"

def operating_dates(cutoff, count=30):
    while count:
        cutoff += timedelta(days=1)
        if cutoff.weekday() != 6:
            yield cutoff
            count -= 1

def forecast(rows, pick_minutes_per_order=None):
    if len(rows) < MIN_DAYS:
        return []
    cutoff = rows[-1]["operating_date"]
    demand = mean(float(r["new_orders"]) for r in rows)
    throughput = mean(float(r["shipped_orders"]) for r in rows)
    backlog = float(rows[-1]["closing_backlog"])
    points = []
    for horizon, target in enumerate(operating_dates(cutoff), 1):
        shipped = min(backlog + demand, throughput)
        backlog = max(0, backlog + demand - shipped)
        metrics = {"demand": demand, "shipments": shipped, "backlog": backlog}
        if pick_minutes_per_order is not None:
            metrics["pick_minutes"] = shipped * pick_minutes_per_order
        points.extend((target, horizon, metric, value) for metric, value in metrics.items())
    return points

def backtest(rows):
    errors = []
    for i in range(MIN_DAYS, len(rows)):
        train = rows[:i]
        actual = float(rows[i]["new_orders"])
        prediction = mean(float(r["new_orders"]) for r in train)
        naive = float(train[-1]["new_orders"])
        errors.append((prediction-actual, naive-actual))
    if not errors:
        return {"n": 0, "mae": None, "bias": None, "naive_mae": None}
    return {"n": len(errors), "mae": mean(abs(a) for a,b in errors),
            "bias": mean(a for a,b in errors), "naive_mae": mean(abs(b) for a,b in errors)}

def inventory_risk(on_hand, outstanding, expected_receipts, daily_demand, days=30):
    """Scenario only: receipts arrive before demand on their expected date."""
    balance = on_hand - outstanding
    first_shortage = 0 if balance < 0 else None
    for day in range(1, days+1):
        balance += expected_receipts.get(day, 0) - daily_demand
        if balance < 0 and first_shortage is None:
            first_shortage = day
    return {"first_shortage_day": first_shortage, "ending_balance": balance}
