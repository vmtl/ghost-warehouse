"""Generate historical opening assignments using isolated warehouse master data."""
import csv
import os
from decimal import Decimal
from pathlib import Path
import psycopg
from psycopg.rows import dict_row

ROOT = Path(__file__).resolve().parents[1] / "data"


def capacity(location, product):
    weight = product["weight_kg"]
    if weight <= 0:
        raise ValueError("Nonpositive product weight")
    return min(location["capacity_units"], int(location["max_weight_kg"] // weight))


def compatible(target, original, product):
    return (target["active"]
            and all(target[k] == original[k] for k in ("zone_id", "storage_type", "secure"))
            and all(target[k + "_cm"] >= product["package_" + k + "_cm"]
                    for k in ("length", "width", "height")))


def redistribute(rows, locations, products):
    by_code = {l["location_code"]: l for l in locations}
    used = {r["location_code"] for r in rows}
    if len(used) != len(rows):
        raise ValueError("Expected unique original locations")
    output = []
    for row in rows:
        original = by_code[row["location_code"]]
        product = products[row["sku"]]
        if not compatible(original, original, product):
            raise ValueError("Incompatible original location")
        remaining = int(row["quantity"])
        keep = min(remaining, capacity(original, product))
        if keep:
            output.append(dict(row, quantity=keep))
        remaining -= keep
        index = 0
        for target in locations:
            if not remaining:
                break
            code = target["location_code"]
            if code in used or not compatible(target, original, product):
                continue
            qty = min(remaining, capacity(target, product))
            if qty <= 0:
                continue
            used.add(code)
            index += 1
            output.append(dict(row, receipt_id=f'{row["receipt_id"]}-R{index}',
                               location_code=code, quantity=qty))
            remaining -= qty
        if remaining:
            raise ValueError(f'Unassigned inventory: {row["sku"]}')
    return output


def main():
    with (ROOT / "initial_inventory.csv").open(newline="") as f:
        rows = list(csv.DictReader(f))
    with psycopg.connect(os.environ["DATABASE_URL"], row_factory=dict_row) as conn:
        locations = conn.execute("SELECT * FROM ghost.locations ORDER BY location_id").fetchall()
        products = {p["sku"]: p for p in conn.execute("SELECT * FROM ghost.products")}
    output = redistribute(rows, locations, products)
    from collections import Counter
    def totals(records):
        result = Counter()
        for r in records:
            result[r["sku"]] += int(r["quantity"])
        return result
    if totals(rows) != totals(output):
        raise ValueError("SKU reconciliation failed")
    fields = ["receipt_id", "sku", "location_code", "quantity", "reorder_point"]
    with (ROOT / "historical_opening_inventory.csv").open("w", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=fields, extrasaction="ignore", lineterminator="\n")
        writer.writeheader()
        writer.writerows(output)


if __name__ == "__main__":
    main()
