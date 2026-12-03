"""Fail-closed release gate for the isolated annual simulation.

The approval artifact must be created only after the real paired benchmark,
including verification of both workflow logs and all final business fingerprints.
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
BRANCHES={"baseline":"br-lively-glitter-bepeoble","accelerated":"br-steep-thunder-belthp08"}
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
    if record.get("schema_version")!=1 or record.get("approved") is not True:
        raise ValueError("Benchmark has not been approved")
    if record.get("implementation_sha256")!=digest or record.get("dates")!=list(WINDOW):
        raise ValueError("Benchmark approval does not match current implementation or window")
    arms=record.get("arms",{})
    if set(arms)!=set(BRANCHES):raise ValueError("Missing paired benchmark evidence")
    totals={}
    for mode,branch in BRANCHES.items():
        arm=arms[mode]
        if arm.get("branch_id")!=branch or arm.get("checks_passed")!=700 or arm.get("checks_failed")!=0:
            raise ValueError("Benchmark branch or reconciliation evidence mismatch")
        if type(arm.get("run_id")) is not int or arm["run_id"]<=0:
            raise ValueError("Missing benchmark run ID")
        timing=arm.get("day_seconds",{})
        if set(timing)!=set(WINDOW) or not all(type(x) in (int,float) and math.isfinite(x) and x>0 for x in timing.values()):
            raise ValueError("Incomplete benchmark timing")
        totals[mode]=sum(timing.values())
        fingerprints=arm.get("fingerprints",{})
        if set(fingerprints)!=ENTITIES:
            raise ValueError("Incomplete final business fingerprints")
        for value in fingerprints.values():
            if not isinstance(value,list) or len(value)!=2 or type(value[0]) is not int or value[0]<0 or not isinstance(value[1],str) or len(value[1])!=32 or any(c not in "0123456789abcdef" for c in value[1]):
                raise ValueError("Invalid final business fingerprint")
        if fingerprints["daily_operations"][0]!=30:
            raise ValueError("Benchmark did not complete all four days")
    if arms["baseline"]["run_id"]==arms["accelerated"]["run_id"]:
        raise ValueError("Benchmark run IDs must identify distinct runs")
    if arms["baseline"]["fingerprints"]!=arms["accelerated"]["fingerprints"]:
        raise ValueError("Benchmark business fingerprints differ")
    if totals["accelerated"]>=totals["baseline"]:
        raise ValueError("Combined acceleration has not demonstrated a runtime improvement")
    return arms["accelerated"]["fingerprints"]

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
