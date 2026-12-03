"""Fixed four-day paired performance benchmark; no production targets."""
import argparse
import json
import os
from datetime import date
from time import monotonic
import psycopg
from psycopg.conninfo import conninfo_to_dict, make_conninfo
from annual_replay import checkpoint, DAYS, START, SEED, SQL
from replay_history import multiplier
from simulate_day import run
from pick_paths import RouteDistanceCache

OPENING=DAYS[:26]
WINDOW=DAYS[26:30]
TARGETS={
    "baseline":("ANNUAL_BASELINE_DATABASE_URL","ep-morning-band-beew1bwq"),
    "accelerated":("ANNUAL_DATABASE_URL","ep-rapid-shadow-besrhi21"),
}
FINGERPRINTS={
    "allocations":(19714,"d0b8111dc1fedafd261b94fef2160076"),
    "daily_operations":(26,"c5bf4f7b263c194d11c7213fe2cd7e0a"),
    "fulfillment_events":(22724,"f25a1f2d77bc01fad50f64238e7bb98a"),
    "historical_scenario":(1,"d27017801c3af60ac5954d37d96af57b"),
    "inbound_receipts":(16270,"192ed8e55d01e510aaef42396581b831"),
    "inventory_balance":(17237,"42ce38bb3d3c1d0afa1e697951a0ce7f"),
    "inventory_movements":(38961,"bcb48d0388d24d6d2e68ded97d29b96d"),
    "order_lines":(31671,"dd55bef9b1647d2520ddd4b529872210"),
    "orders":(10517,"d631e2e89ffb2ccd7393c5dc4a8def45"),
    "pick_tasks":(5681,"89b08c39cd13132a5174ca27856cba12"),
    "purchase_order_lines":(13220,"a5830c3edc4d5da4284cfc3b7711a87e"),
    "purchase_orders":(777,"5693076a8804e047dd832fa531136c95"),
}

def connection(mode,raw):
    _,endpoint=TARGETS[mode]
    cfg=conninfo_to_dict(raw)
    if (cfg.get("host")!=endpoint+".c-9.us-east-2.aws.neon.tech"
        or cfg.get("user")!="historical_runner" or cfg.get("dbname")!="neondb"
        or cfg.get("port","5432")!="5432" or not cfg.get("password")):
        raise ValueError("Unexpected benchmark endpoint, role or database")
    return make_conninfo(host=cfg["host"],port=5432,user="historical_runner",
        dbname="neondb",password=cfg["password"],sslmode="verify-full",
        sslrootcert="/etc/ssl/certs/ca-certificates.crt",channel_binding="require",
        connect_timeout=15)

def remaining(dates):
    dates=tuple(dates)
    if not 26<=len(dates)<=30 or dates!=DAYS[:len(dates)]:
        raise ValueError("Checkpoint outside approved four-day benchmark")
    return WINDOW[len(dates)-26:]

def inspect(url,mode):
    with psycopg.connect(url) as c:
        c.execute("SET TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY")
        c.execute("SET LOCAL TIME ZONE 'UTC'")
        audit_start=monotonic()
        dates=checkpoint(c,"optimized",require_index=mode=="accelerated",accelerated_audit=mode=="accelerated")
        print("BENCHMARK_AUDIT "+json.dumps({"mode":mode,"days":len(dates),"seconds":round(monotonic()-audit_start,3)}),flush=True)
        pending=remaining(dates)
        rows=c.execute((SQL/"replay_business_fingerprints.sql").read_text()).fetchall()
        actual={entity:(int(count),digest) for entity,count,digest in rows}
        if len(rows)!=12 or set(actual)!=set(FINGERPRINTS):
            raise ValueError("Unexpected fingerprint coverage")
        if len(dates)==26 and actual!=FINGERPRINTS:
            raise ValueError("Opening fingerprint mismatch")
        return tuple(dates),pending,actual

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--mode",choices=tuple(TARGETS),required=True)
    p.add_argument("--validate-only",action="store_true")
    args=p.parse_args()
    urls={m:connection(m,os.environ[key]) for m,(key,_) in TARGETS.items()}
    for mode,url in urls.items():
        dates,pending,_=inspect(url,mode)
        print(f"{mode}: {len(dates)} reconciled operating days; {len(pending)} remaining",flush=True)
    if args.validate_only:return
    mode=args.mode
    url=urls[mode]
    os.environ.update(DATABASE_URL=url,GHOST_RECEIVING_MODE="optimized",
        GHOST_ICQA_PERSIST="0",GHOST_BATCH_ORDER_LINES="1" if mode=="accelerated" else "0",
        GHOST_BULK_WRITES="1" if mode=="accelerated" else "0",
        GHOST_INDEXED_RECEIVING="1" if mode=="accelerated" else "0",
        GHOST_REUSE_DAILY_READS="1" if mode=="accelerated" else "0",
        GHOST_REPLENISHMENT_MODE="static")
    with psycopg.connect(url,autocommit=True) as lock:
        if not lock.execute("SELECT pg_try_advisory_lock(612007)").fetchone()[0]:
            raise RuntimeError("Benchmark target already locked")
        dates,pending,_=inspect(url,mode)
        route_cache=None
        if mode=='accelerated':
            setup_start=monotonic()
            route_cache=RouteDistanceCache.from_locations()
            print('BENCHMARK_SETUP '+json.dumps({'mode':mode,'seconds':round(monotonic()-setup_start,3)}),flush=True)
        for day in pending:
            lock.execute("SELECT 1").fetchone()
            start=monotonic()
            message=run(day,historical_opening=START,scenario_seed=SEED,demand_multiplier=multiplier(day),
                        connection=lock if mode=='accelerated' else None,route_cache=route_cache)
            elapsed=monotonic()-start
            print(message,flush=True)
            print("BENCHMARK_DAY "+json.dumps({"mode":mode,"date":day.isoformat(),
                "seconds":round(elapsed,3)}),flush=True)
        final,_,fingerprints=inspect(url,mode)
        if final!=DAYS[:30]:raise RuntimeError("Four-day benchmark incomplete")
        print("BENCHMARK_FINAL "+json.dumps({"mode":mode,"through":final[-1].isoformat(),
              "fingerprints":fingerprints}),flush=True)

if __name__=="__main__":main()
