"""Compare normalized business records from two isolated, completed replays."""
import os
from pathlib import Path
import psycopg
from psycopg.conninfo import conninfo_to_dict, make_conninfo

ROOT = Path(__file__).resolve().parents[1]
ENTITIES = frozenset(("orders","order_lines","allocations","fulfillment_events","pick_tasks",
    "inventory_movements","purchase_orders","purchase_order_lines","inbound_receipts",
    "daily_operations","inventory_balance","historical_scenario"))
HOSTS = frozenset(("ep-icy-king-beoea57o","ep-frosty-brook-be124ntv"))

def compare(left, right):
    def index(rows):
        result = {name:(count,digest) for name,count,digest in rows}
        if len(rows) != len(result) or set(result) != ENTITIES:
            raise ValueError("Missing, unexpected or duplicate entity")
        if any(count < 0 or len(digest) != 32 for count,digest in result.values()):
            raise ValueError("Invalid fingerprint")
        if result["daily_operations"][0] == 0 or result["orders"][0] == 0 or result["historical_scenario"][0] != 1:
            raise ValueError("Replay has insufficient operating history")
        return result
    a,b=index(left),index(right)
    return [(name,a[name][0],b[name][0],a[name]==b[name]) for name in sorted(ENTITIES)]

def read(url, endpoint):
    cfg=conninfo_to_dict(url)
    if cfg.get("host") not in (endpoint+".c-9.us-east-2.aws.neon.tech",endpoint+"-pooler.c-9.us-east-2.aws.neon.tech") or cfg.get("user")!="historical_runner" or cfg.get("dbname")!="neondb" or cfg.get("port","5432")!="5432" or not cfg.get("password"):
        raise ValueError("Unexpected isolated replay target")
    secure=make_conninfo(host=cfg["host"],port=5432,user="historical_runner",dbname="neondb",password=cfg["password"],sslmode="verify-full",sslrootcert="/etc/ssl/certs/ca-certificates.crt",channel_binding="require",connect_timeout=15)
    with psycopg.connect(secure) as conn:
        conn.execute("SET TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY")
        conn.execute("SET LOCAL TIME ZONE 'UTC'")
        if conn.execute("SELECT count(*) FROM ghost.pilot_imports").fetchone()[0]:
            raise ValueError("Production pilot detected")
        return conn.execute((ROOT/"sql/replay_business_fingerprints.sql").read_text()).fetchall()

def main():
    # Require explicitly supplied isolated endpoint names; no production fallback.
    endpoints=[os.environ["REPLAY_LEFT_ENDPOINT"],os.environ["REPLAY_RIGHT_ENDPOINT"]]
    if endpoints[0]==endpoints[1] or any(e not in HOSTS for e in endpoints):
        raise ValueError("Two distinct allowlisted replay endpoints required")
    rows=compare(read(os.environ["REPLAY_LEFT_DATABASE_URL"],endpoints[0]),read(os.environ["REPLAY_RIGHT_DATABASE_URL"],endpoints[1]))
    for name,a,b,match in rows:
        print(f"{name}: {a} / {b} | {'MATCH' if match and a else 'EMPTY (not exercised)' if match else 'MISMATCH'}")
    if not all(row[-1] for row in rows):
        raise SystemExit("Replay reproducibility failed")

if __name__=="__main__":
    main()
