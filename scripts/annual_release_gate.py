"""Fail-closed release gate for the isolated annual simulation.

The approval artifact must be created only after the real accelerated integration run,
including verification of workflow logs, reconciliation and live final fingerprints.
No control-run equivalence or comparative speedup is claimed.
It is intentionally absent before benchmark closeout.
"""
import hashlib
import json
import math
from pathlib import Path
import psycopg

ROOT=Path(__file__).resolve().parents[1]
APPROVAL=ROOT/"docs/evidence/annual-performance-approved.json"
WINDOW=("2025-12-31","2026-01-01","2026-01-02","2026-01-03")
BRANCH="br-steep-thunder-belthp08"
ENTITIES=frozenset(("allocations","daily_operations","fulfillment_events","historical_scenario",
    "inbound_receipts","inventory_balance","inventory_movements","order_lines","orders",
    "pick_tasks","purchase_order_lines","purchase_orders"))

def implementation_digest(root=ROOT):
    files=sorted([*root.glob("scripts/*.py"),*root.glob("sql/*.sql"),
                  root/"data/locations.csv",root/".github/workflows/annual_historical_replay.yml",
                  root/".github/workflows/annual_performance_benchmark.yml"])
    digest=hashlib.sha256()
    for path in files:
        digest.update(path.relative_to(root).as_posix().encode()+b"\0")
        digest.update(hashlib.sha256(path.read_bytes()).digest())
    return digest.hexdigest()

def validate_approval(record,digest):
    if record.get("schema_version")!=2 or record.get("approved") is not True or record.get("validation_type")!="accelerated_only":
        raise ValueError("Accelerated validation has not been approved")
    if record.get("implementation_sha256")!=digest or record.get("dates")!=list(WINDOW):
        raise ValueError("Approval does not match current implementation or window")
    arm=record.get("accelerated",{})
    if arm.get("branch_id")!=BRANCH or arm.get("checks_passed")!=700 or arm.get("checks_failed")!=0:
        raise ValueError("Validation branch or reconciliation evidence mismatch")
    runs=arm.get("run_ids",[])
    if not isinstance(runs,list) or not runs or any(type(r) is not int or r<=0 for r in runs) or len(set(runs))!=len(runs):
        raise ValueError("Missing or duplicate validation run IDs")
    timing=arm.get("day_seconds",{})
    if set(timing)!=set(WINDOW) or not all(type(x) in (int,float) and math.isfinite(x) and x>0 for x in timing.values()):
        raise ValueError("Incomplete validation timing")
    fingerprints=arm.get("fingerprints",{})
    if set(fingerprints)!=ENTITIES:
        raise ValueError("Incomplete final business fingerprints")
    for value in fingerprints.values():
        if not isinstance(value,list) or len(value)!=2 or type(value[0]) is not int or value[0]<0 or not isinstance(value[1],str) or len(value[1])!=32 or any(c not in "0123456789abcdef" for c in value[1]):
            raise ValueError("Invalid final business fingerprint")
    if fingerprints["daily_operations"][0]!=30:
        raise ValueError("Validation did not complete all four days")
    return fingerprints

def require_approval(url,dates):
    if not APPROVAL.is_file():
        raise RuntimeError("Annual replay blocked: verified benchmark approval artifact is missing")
    expected=validate_approval(json.loads(APPROVAL.read_text(encoding="utf-8")),implementation_digest())
    if len(dates)<30:
        raise ValueError("Accelerated benchmark checkpoint is incomplete")
    if len(dates)==30:
        with psycopg.connect(url) as conn:
            conn.execute("SET TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY")
            conn.execute("SET LOCAL TIME ZONE 'UTC'")
            rows=conn.execute((ROOT/"sql/replay_business_fingerprints.sql").read_text()).fetchall()
            actual={entity:[int(count),digest] for entity,count,digest in rows}
            if len(rows)!=12 or actual!=expected:
                raise ValueError("Live benchmark checkpoint no longer matches approved evidence")
    # Later checkpoints still receive the complete operational and financial audit.
    return True
