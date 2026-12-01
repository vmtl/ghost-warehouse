"""ICQA count submission and investigation closure, without stock adjustments."""


def submit_count(cursor, cycle_count_id, counted_quantity, counted_at):
    """Record one independent count. Variances stay open for investigation."""
    if not isinstance(counted_quantity, int) or counted_quantity < 0:
        raise ValueError("Counted quantity must be a nonnegative integer")
    row = cursor.execute("""
        SELECT system_quantity, status
        FROM ghost.icqa_cycle_counts
        WHERE cycle_count_id=%s FOR UPDATE
    """, (cycle_count_id,)).fetchone()
    if row is None:
        raise ValueError(f"Unknown cycle_count_id={cycle_count_id}")
    expected, status = row
    if status != "PLANNED":
        raise ValueError(f"Count {cycle_count_id} is already {status}")
    new_status = "PASS" if counted_quantity == expected else "INVESTIGATE"
    cursor.execute("""
        UPDATE ghost.icqa_cycle_counts
        SET counted_quantity=%s, counted_at=%s, status=%s
        WHERE cycle_count_id=%s
    """, (counted_quantity, counted_at, new_status, cycle_count_id))
    return {"cycle_count_id": cycle_count_id, "expected": expected,
            "counted": counted_quantity, "variance": counted_quantity - expected,
            "status": new_status}


def resolve_investigation(cursor, cycle_count_id, root_cause, resolution, resolved_at,
                          investigation_notes=None):
    """Close a discrepancy only with documented cause and resolution.

    This records the investigation; it never changes inventory balances.
    """
    if not root_cause or not root_cause.strip():
        raise ValueError("Root cause is required")
    if not resolution or not resolution.strip():
        raise ValueError("Resolution is required")
    row = cursor.execute("""
        SELECT status FROM ghost.icqa_cycle_counts
        WHERE cycle_count_id=%s FOR UPDATE
    """, (cycle_count_id,)).fetchone()
    if row is None:
        raise ValueError(f"Unknown cycle_count_id={cycle_count_id}")
    if row[0] != "INVESTIGATE":
        raise ValueError(f"Cannot resolve count with status {row[0]}")
    cursor.execute("""
        UPDATE ghost.icqa_cycle_counts
        SET status='RESOLVED', root_cause=%s, resolution=%s,
            investigation_notes=%s, resolved_at=%s
        WHERE cycle_count_id=%s
    """, (root_cause.strip(), resolution.strip(), investigation_notes,
          resolved_at, cycle_count_id))
    return {"cycle_count_id": cycle_count_id, "status": "RESOLVED"}
