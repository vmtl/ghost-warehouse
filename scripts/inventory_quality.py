"""Fail-fast location-level inventory reconciliation with movement diagnostics.

Runs inside the caller's daily transaction. Any raised exception rolls it back.
"""
def assert_inventory_matches(cursor, expected, *, rows=None):
    if rows is None:
        rows = cursor.execute(
            'SELECT product_id, location_id, on_hand FROM ghost.inventory_balance').fetchall()
    actual = {}
    for pid, lid, qty in rows:
        key = (pid, lid)
        if key in actual:
            raise RuntimeError(f'Duplicate inventory balance: product_id={pid}, location_id={lid}')
        if qty != int(qty):
            raise RuntimeError(f'Fractional inventory balance: product_id={pid}, location_id={lid}, quantity={qty}')
        actual[key] = int(qty)
    for key, qty in expected.items():
        if qty != int(qty):
            raise RuntimeError(f'Fractional expected inventory: key={key}, quantity={qty}')
    expected = {key: int(qty) for key, qty in expected.items()}
    for pid, lid in sorted(set(expected) | set(actual)):
        want, got = expected.get((pid, lid), 0), actual.get((pid, lid), 0)
        if want == got and want >= 0:
            continue
        movement = cursor.execute("""
            SELECT movement_id, movement_type, quantity, reference_type, reference_id
            FROM ghost.inventory_movements
            WHERE product_id=%s AND (from_location_id=%s OR to_location_id=%s)
            ORDER BY occurred_at DESC, movement_id DESC LIMIT 1
        """, (pid, lid, lid)).fetchone()
        hint = (f"latest movement id={movement[0]}, type={movement[1]}, "
                f"quantity={movement[2]}, reference={movement[3]}/{movement[4]}"
                if movement else "no inventory movements found")
        raise RuntimeError(
            f"Inventory variance: product_id={pid}, location_id={lid}, "
            f"expected={want}, actual={got}, variance={got-want}, "
            f"negative_stock={want < 0 or got < 0}; {hint}")
