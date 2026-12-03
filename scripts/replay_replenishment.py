"""Guarded paired replenishment replay for the two verified isolated labs."""
import argparse
import os
from datetime import date
from pathlib import Path
import psycopg
from psycopg.conninfo import conninfo_to_dict, make_conninfo
from replay_history import operating_dates,multiplier
from simulate_day import run
from audit_history import validate

OPENING=date(2025,12,1)
CHECKPOINT=date(2025,12,30)
START=date(2025,12,31)
END=date(2026,1,30)
SEED=20251201
ROOT=Path(__file__).resolve().parents[1]
ENDPOINTS={"static":"ep-hidden-mud-bejjvvzs.c-9.us-east-2.aws.neon.tech","predictive":"ep-aged-wave-beb2s68z.c-9.us-east-2.aws.neon.tech"}
OPENING_DIGESTS={
 "allocations":"d0b8111dc1fedafd261b94fef2160076",
 "daily_operations":"c5bf4f7b263c194d11c7213fe2cd7e0a",
 "fulfillment_events":"f25a1f2d77bc01fad50f64238e7bb98a",
 "historical_scenario":"d27017801c3af60ac5954d37d96af57b",
 "inbound_receipts":"192ed8e55d01e510aaef42396581b831",
 "inventory_balance":"42ce38bb3d3c1d0afa1e697951a0ce7f",
 "inventory_movements":"bcb48d0388d24d6d2e68ded97d29b96d",
 "order_lines":"dd55bef9b1647d2520ddd4b529872210",
 "orders":"d631e2e89ffb2ccd7393c5dc4a8def45",
 "pick_tasks":"89b08c39cd13132a5174ca27856cba12",
 "purchase_order_lines":"a5830c3edc4d5da4284cfc3b7711a87e",
 "purchase_orders":"5693076a8804e047dd832fa531136c95",
}

def secure_url(mode,url):
    if not all(ENDPOINTS.values()):
        raise RuntimeError("Paired experiment databases are not both provisioned")
    endpoint=ENDPOINTS[mode]
    if not url.strip():
        raise ValueError(f"{mode}: missing GitHub environment secret")
    try:
        cfg=conninfo_to_dict(url)
    except Exception:
        raise ValueError(f"{mode}: secret is not a PostgreSQL connection string") from None
    problems=[]
    if cfg.get("host") not in (endpoint,endpoint.replace(".c-9.","-pooler.c-9.")):
        problems.append("wrong branch endpoint")
    if cfg.get("user")!="historical_runner":
        problems.append("wrong role (expected historical_runner)")
    if cfg.get("dbname")!="neondb":
        problems.append("wrong database (expected neondb)")
    if cfg.get("port","5432")!="5432":
        problems.append("wrong port")
    if not cfg.get("password"):
        problems.append("missing password")
    if problems:
        raise ValueError(f"{mode}: "+", ".join(problems))
    return make_conninfo(host=cfg["host"],port=5432,user="historical_runner",dbname="neondb",password=cfg["password"],sslmode="verify-full",sslrootcert="/etc/ssl/certs/ca-certificates.crt",channel_binding="require",connect_timeout=15)

def audit(conn,through):
    expected=set(operating_dates(OPENING,through))
    rows=conn.execute((ROOT/"sql/historical_reconciliation.sql").read_text()).fetchall()
    fin=conn.execute((ROOT/"sql/historical_financial_reconciliation.sql").read_text()).fetchall()
    if {d for d,_,_ in fin}!=expected or len(rows)+len(fin)!=10+23*len(expected):
        raise ValueError("Incomplete reconciliation coverage")
    validate(rows+fin,expected)

def checkpoint(url,mode):
    with psycopg.connect(url) as conn:
        conn.execute("SET TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY")
        conn.execute("SET LOCAL TIME ZONE 'UTC'")
        if conn.execute("SELECT 1 FROM ghost.pilot_imports LIMIT 1").fetchone():
            raise RuntimeError("Production pilot detected")
        if conn.execute("SELECT opening_date,seed,profile FROM ghost.historical_scenario").fetchone()!=(OPENING,SEED,"seasonal-v1"):
            raise RuntimeError("Scenario mismatch")
        # Required explicit mode marker is installed separately by the database owner.
        if conn.execute("SELECT mode FROM ghost.replenishment_experiment_config WHERE singleton").fetchone()!=(mode,):
            raise RuntimeError("Experiment policy mismatch")
        dates=[r[0] for r in conn.execute("SELECT operating_date FROM ghost.daily_operations ORDER BY operating_date")]
        if not dates or not CHECKPOINT<=dates[-1]<=END or dates!=list(operating_dates(OPENING,dates[-1])):
            raise RuntimeError("Invalid replay checkpoint")
        audit(conn,dates[-1])
        if dates[-1]==CHECKPOINT:
            digests={name:digest for name,_,digest in conn.execute((ROOT/"sql/replay_business_fingerprints.sql").read_text())}
            if digests!=OPENING_DIGESTS:
                raise RuntimeError("Opening business records differ")
        return dates[-1]

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--mode",choices=tuple(ENDPOINTS),required=True)
    p.add_argument("--through",type=date.fromisoformat,default=END)
    p.add_argument("--max-days",type=int,default=7)
    p.add_argument("--validate-only",action="store_true")
    a=p.parse_args()
    if not START<=a.through<=END or a.through.weekday()==6 or not 1<=a.max_days<=7:
        p.error("Invalid operating window")
    url=secure_url(a.mode,os.environ["STATIC_REPLENISHMENT_DATABASE_URL" if a.mode=="static" else "PREDICTIVE_REPLENISHMENT_DATABASE_URL"])
    if a.validate_only:
        for mode,key in (("static","STATIC_REPLENISHMENT_DATABASE_URL"),("predictive","PREDICTIVE_REPLENISHMENT_DATABASE_URL")):
            verified=secure_url(mode,os.environ[key])
            print("Verified",mode,"checkpoint",checkpoint(verified,mode),flush=True)
        return
    # Direct session lock serializes paired replay attempts on each database.
    direct=conninfo_to_dict(url);direct["host"]=direct["host"].replace("-pooler.c-9.",".c-9.")
    with psycopg.connect(make_conninfo(**direct),autocommit=True) as guard:
        if not guard.execute("SELECT pg_try_advisory_lock(612009)").fetchone()[0]:
            raise RuntimeError("Another replenishment replay owns this database")
        last=checkpoint(url,a.mode)
        os.environ.update(DATABASE_URL=url,GHOST_REPLENISHMENT_MODE=a.mode,GHOST_RECEIVING_MODE="optimized",GHOST_ICQA_PERSIST="0")
        remaining=[d for d in operating_dates(START,a.through) if d>last][:a.max_days]
        for day in remaining:
            print(run(day,historical_opening=OPENING,scenario_seed=SEED,demand_multiplier=multiplier(day)),flush=True)
        print("Validated checkpoint:",checkpoint(url,a.mode),flush=True)

if __name__=="__main__":
    main()
