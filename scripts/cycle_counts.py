"""Deterministic ICQA cycle-count planning and variance classification.

This is a pure planning module: it does not fabricate physical observations,
alter inventory, or write to the warehouse database.
"""
import hashlib


def select_cycle_counts(balances, operating_date, sample_size=25):
    """Select distinct (product_id, location_id) balances reproducibly.

    balances: iterable of (product_id, location_id, system_quantity).
    """
    if sample_size < 0:
        raise ValueError("sample_size must be nonnegative")
    candidates = {}
    for product_id, location_id, quantity in balances:
        key = (product_id, location_id)
        if key in candidates:
            raise ValueError(f"Duplicate balance for {key}")
        if int(quantity) < 0:
            raise ValueError(f"Negative balance for {key}")
        candidates[key] = int(quantity)
    def rank(key):
        digest = hashlib.sha256(
            f"{operating_date}:{key[0]}:{key[1]}".encode("utf-8")
        ).hexdigest()
        return digest, key
    selected = sorted(candidates, key=rank)[:sample_size]
    return [(pid, lid, candidates[(pid, lid)]) for pid, lid in selected]


def evaluate_cycle_count(product_id, location_id, system_quantity, counted_quantity):
    """Classify an independent physical count with zero variance tolerance."""
    expected, counted = int(system_quantity), int(counted_quantity)
    if expected < 0 or counted < 0:
        raise ValueError("Inventory counts must be nonnegative")
    difference = counted - expected
    return {
        "product_id": product_id,
        "location_id": location_id,
        "system_quantity": expected,
        "counted_quantity": counted,
        "variance": difference,
        "status": "PASS" if difference == 0 else "INVESTIGATE",
    }


def run_cycle_count_audit(balances, operating_date, observations=None, sample_size=25):
    """Plan daily counts; evaluate only independently supplied observations.

    observations maps (product_id, location_id) to observed integer counts.
    Without observations the counts remain PLANNED, never falsely PASS.
    """
    planned = select_cycle_counts(balances, operating_date, sample_size)
    observations = {} if observations is None else observations
    selected = {(pid, lid) for pid, lid, _ in planned}
    unexpected = set(observations) - selected
    if unexpected:
        raise ValueError(f"Observations for unselected locations: {sorted(unexpected)}")
    results = []
    for pid, lid, qty in planned:
        if (pid, lid) not in observations:
            results.append(dict(product_id=pid, location_id=lid,
                                system_quantity=qty, counted_quantity=None,
                                variance=None, status="PLANNED"))
        else:
            result = evaluate_cycle_count(pid, lid, qty, observations[(pid, lid)])
            if result["status"] == "INVESTIGATE":
                raise RuntimeError(
                    f"Cycle count variance: product_id={pid}, location_id={lid}, "
                    f"expected={qty}, counted={result['counted_quantity']}, "
                    f"variance={result['variance']}")
            results.append(result)
    return results
