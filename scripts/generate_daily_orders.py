"""Deterministic synthetic daily demand; no database writes in this module."""
from datetime import datetime, time, timedelta
from random import Random


def generate(day, customers, products, tz, *, scenario_seed=None, demand_multiplier=1.0):
    """Customers: (id, channel); products: (id, retail_price)."""
    if day.weekday() == 6:
        raise ValueError('Sunday is not an operating day')
    if not customers or not products:
        raise ValueError('Active customers and products are required')
    if not 0 < demand_multiplier <= 5:
        raise ValueError('Demand multiplier must be in (0, 5]')
    rng = Random(day.toordinal() if scenario_seed is None else f'{scenario_seed}:{day.isoformat()}')
    start = datetime.combine(day, time(6), tzinfo=tz)
    count = round(rng.randint(150, 400) * demand_multiplier)
    arrivals = sorted(rng.randrange(16 * 3600) for _ in range(count))
    result = []
    for i, seconds in enumerate(arrivals, 1):
        customer, channel = rng.choice(customers)
        lines = [(pid, rng.randint(1, 3), price)
                 for pid, price in rng.sample(products, rng.randint(1, min(5, len(products))))]
        result.append((f'DAY-{day:%Y%m%d}-{i:04d}', customer, channel,
                       start + timedelta(seconds=seconds), lines))
    return result
