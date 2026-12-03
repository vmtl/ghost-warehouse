"""Annual replay orchestration. Planning is offline; execution requires a pinned isolated target."""
import argparse
import json
import os
from datetime import date, timedelta
from pathlib import Path
from time import monotonic
import psycopg
from psycopg.conninfo import conninfo_to_dict, make_conninfo
from replay_history import operating_dates, multiplier
from simulate_day import run
from pick_paths import RouteDistanceCache
from audit_history import validate
from collections import Counter

START=date(2025,12,1)
END=date(2026,11,30)
SEED=20251201
DAYS=tuple(operating_dates(START,END))
SQL=Path(__file__).resolve().parents[1]/"sql"
# Dedicated accelerated annual target; never use production or the source checkpoint.
ANNUAL_ENDPOINTS=frozenset({'ep-rapid-shadow-besrhi21'})

def month_plan():
    return [(f"{y:04d}-{m:02d}", tuple(d for d in DAYS if (d.year,d.month)==(y,m)))
            for y,m in [(2025,12)]+[(2026,m) for m in range(1,12)]]

def remaining(dates, through, max_days):
    if through not in DAYS or not 1<=max_days<=31:
        raise ValueError("Invalid annual batch boundary or size")
    if tuple(dates)!=DAYS[:len(dates)]:
        raise ValueError("Noncontiguous annual checkpoint")
    if dates and dates[-1]>through:
        raise ValueError("Target precedes existing checkpoint")
    pending=[d for d in DAYS[len(dates):] if d<=through]
    if not pending:return []
    first=pending[0]
    return [d for d in pending if (d.year,d.month)==(first.year,first.month)][:max_days]

def secure_connection(url):
    cfg=conninfo_to_dict(url)
    hosts={h+suffix for h in ANNUAL_ENDPOINTS for suffix in (".c-9.us-east-2.aws.neon.tech","-pooler.c-9.us-east-2.aws.neon.tech")}
    if cfg.get("host") not in hosts or cfg.get("user")!="historical_runner" or cfg.get("dbname")!="neondb" or cfg.get("port","5432")!="5432" or not cfg.get("password"):
        raise ValueError("Annual database not provisioned or connection target not approved")
    return make_conninfo(host=cfg["host"],port=5432,user="historical_runner",dbname="neondb",password=cfg["password"],sslmode="verify-full",sslrootcert="/etc/ssl/certs/ca-certificates.crt",channel_binding="require",connect_timeout=15)

OPERATIONAL_CHECKS=frozenset(("inventory_equation","inventory_ledger","backlog_equation",
    "inventory_continuity","backlog_continuity","calendar_continuity","order_count",
    "shipment_count","shipment_units","receipt_units","purchase_count","purchase_units","purchase_value"))
GLOBAL_CHECKS=frozenset(("opening_inventory_ledger","no_negative_stock","no_production_pilot",
    "receipt_movement_match","no_over_receipt","shipped_line_allocation","latest_inventory_balance",
    "latest_backlog_balance","no_unreported_transaction_dates","historical_days_present"))
FINANCIAL_CHECKS=frozenset(("financial_shipped_orders","financial_shipped_units","financial_revenue",
    "financial_cogs","financial_gross_profit","financial_labor","financial_packaging",
    "financial_freight","financial_facility","financial_operating_income"))

def validate_coverage(operational,financial,dates):
    expected_ops=Counter((d,n) for d in dates for n in OPERATIONAL_CHECKS)
    expected_ops.update((None,n) for n in GLOBAL_CHECKS)
    expected_fin=Counter((d,n) for d in dates for n in FINANCIAL_CHECKS)
    if Counter((d,n) for d,n,_ in operational)!=expected_ops or Counter((d,n) for d,n,_ in financial)!=expected_fin:
        raise ValueError("Incomplete or duplicate annual audit coverage")
    return validate(operational+financial,set(dates))

def checkpoint(conn, mode, *, require_index=True, accelerated_audit=False):
    if conn.execute("SELECT current_user,current_database()").fetchone()!=("historical_runner","neondb"):
        raise ValueError("Unexpected annual database identity")
    if conn.execute("SELECT count(*) FROM ghost.pilot_imports").fetchone()[0]:
        raise ValueError("Production pilot detected")
    if conn.execute("SELECT opening_date,seed,profile FROM ghost.historical_scenario").fetchall()!=[(START,SEED,"seasonal-v1")]:
        raise ValueError("Annual scenario mismatch")
    if conn.execute("SELECT opening_date,end_date,seed,profile,receiving_mode FROM ghost.annual_replay_config").fetchall()!=[(START,END,SEED,"seasonal-v1",mode)]:
        raise ValueError("Annual strategy or configuration mismatch")
    if mode!="optimized":raise ValueError("Only optimized receiving is approved for this target")
    idx=conn.execute("SELECT indisvalid AND indisready FROM pg_index WHERE indexrelid=to_regclass('ghost.order_lines_order_id_line_idx')").fetchone()
    if require_index and idx!=(True,):raise ValueError("Required order-line index is missing or invalid")
    if not require_index and idx is not None:raise ValueError("Baseline must have no covering index")
    opening=conn.execute("SELECT count(*),coalesce(sum(quantity),0) FROM ghost.inventory_movements WHERE reference_type='INITIAL_RECEIPT'").fetchone()
    if opening!=(2977,19870):raise ValueError("Opening ledger mismatch")
    dates=[r[0] for r in conn.execute("SELECT operating_date FROM ghost.daily_operations ORDER BY operating_date").fetchall()]
    if tuple(dates)!=DAYS[:len(dates)]:raise ValueError("Noncontiguous annual checkpoint")
    if not dates:
        for table in ("orders","order_lines","purchase_orders","purchase_order_lines","inbound_receipts","allocations","pick_tasks","fulfillment_events"):
            if conn.execute(f"SELECT count(*) FROM ghost.{table}").fetchone()[0]:raise ValueError("Unexpected opening transactions")
        if conn.execute("SELECT count(*) FROM ghost.inventory_movements").fetchone()[0]!=2977:raise ValueError("Unexpected opening ledger")
        if conn.execute("SELECT coalesce(sum(on_hand),0) FROM ghost.inventory_balance").fetchone()[0]!=19870:raise ValueError("Unexpected opening balance")
        return dates
    audit_file="historical_reconciliation_accelerated.sql" if accelerated_audit else "historical_reconciliation.sql"
    a=conn.execute((SQL/audit_file).read_text()).fetchall()
    f=conn.execute((SQL/"historical_financial_reconciliation.sql").read_text()).fetchall()
    validate_coverage(a,f,dates)
    return dates

def checked(url,mode):
    with psycopg.connect(url) as conn:
        conn.execute("SET TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY")
        return checkpoint(conn,mode,accelerated_audit=True)

def batch_result(before,after,through):
    if through not in DAYS or tuple(before)!=DAYS[:len(before)] or tuple(after)!=DAYS[:len(after)]:
        raise ValueError("Invalid annual result checkpoint")
    if len(after)<len(before) or (after and after[-1]>through):
        raise ValueError("Unexpected annual result boundary")
    complete=bool(after and after[-1]==through)
    committed=len(after)-len(before)
    if not complete and committed==0:
        raise RuntimeError("Annual batch made no progress; automatic continuation stopped")
    return {"complete":complete,"committed":committed,"days":len(after),
            "through":after[-1].isoformat() if after else None,
            "target":through.isoformat(),"remaining":DAYS.index(through)+1-len(after)}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--plan",action="store_true")
    p.add_argument("--validate-only",action="store_true")
    p.add_argument("--through",type=date.fromisoformat,default=END)
    p.add_argument("--max-days",type=int,default=31)
    p.add_argument("--result-file",type=Path)
    p.add_argument("--budget-minutes",type=int,default=240)
    p.add_argument("--mode",choices=("control","optimized"))
    args=p.parse_args()
    if args.plan:
        for month,days in month_plan():print(f"{month}: {len(days)} operating days ({days[0]} to {days[-1]})")
        print(f"Total: {len(DAYS)} operating days")
        return
    if args.mode!="optimized" or not 1<=args.budget_minutes<=300:p.error("Approved optimized strategy and valid budget required")
    url=secure_connection(os.environ["ANNUAL_DATABASE_URL"])
    os.environ["DATABASE_URL"]=url
    os.environ["GHOST_RECEIVING_MODE"]=args.mode
    os.environ["GHOST_ICQA_PERSIST"]="0"
    os.environ["GHOST_BATCH_ORDER_LINES"]="1"
    os.environ["GHOST_BULK_WRITES"]="1"
    os.environ["GHOST_INDEXED_RECEIVING"]="1"
    os.environ["GHOST_REUSE_DAILY_READS"]="1"
    os.environ["GHOST_REPLENISHMENT_MODE"]="static"
    # Direct session lock coordinates annual orchestrators; daily engine retains its own transaction lock.
    # Use direct connection for session lock, never a transaction pooler.
    cfg=conninfo_to_dict(url)
    if "-pooler." in cfg["host"]:raise ValueError("Annual execution requires direct endpoint")
    if args.validate_only:
        dates=checked(url,args.mode)
        batch=remaining(dates,args.through,args.max_days)
        print(f"Validated accelerated checkpoint: {len(dates)}/{len(DAYS)} days; next bounded batch: {len(batch)} days; no writes",flush=True)
        return
    with psycopg.connect(url,autocommit=True) as guard:
        if not guard.execute("SELECT pg_try_advisory_lock(612007)").fetchone()[0]:raise RuntimeError("Another annual replay owns the lock")
        from annual_release_gate import require_approval
        dates=checked(url,args.mode)
        require_approval(url,dates)
        batch=remaining(dates,args.through,args.max_days)
        started=monotonic()
        route_cache=RouteDistanceCache.from_locations() if batch else None
        committed=0
        for day in batch:
            if monotonic()-started>=args.budget_minutes*60:break
            if not guard.execute("SELECT 1").fetchone():raise RuntimeError("Annual lock connection lost")
            print(run(day,historical_opening=START,scenario_seed=SEED,demand_multiplier=multiplier(day),
                      connection=guard,route_cache=route_cache),flush=True)
            committed+=1
        after=checked(url,args.mode)
        if tuple(after)!=tuple(dates)+tuple(batch[:committed]):raise ValueError("Unexpected checkpoint changes")
        print(f"Batch committed {committed}; reconciled {len(after)}/{len(DAYS)} operating days",flush=True)
        result=batch_result(dates,after,args.through)
        if args.result_file:
            args.result_file.write_text(json.dumps(result)+"\n",encoding="utf-8")
        print("ANNUAL_BATCH_RESULT "+json.dumps(result),flush=True)

if __name__=="__main__":main()
