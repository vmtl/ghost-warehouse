"""Ghost Warehouse purchasing policy. CLI is read-only; integration calls create_purchase_orders."""
import argparse
import os
from collections import defaultdict
from datetime import date, timedelta
from decimal import Decimal

import psycopg


def delivery_date(day, lead):
    due = day + timedelta(days=lead)
    if due.weekday() == 6:
        due += timedelta(days=1)
    return due


def plan(rows):
    groups = defaultdict(list)
    for pid, sku, supplier, code, lead, minimum, cost, reorder, on_hand, inbound, demand in rows:
        position = on_hand + inbound - demand
        if position < reorder:
            target = max(2 * reorder, reorder + 1)
            quantity = target - position
            groups[(supplier, code, lead, minimum)].append((pid, sku, quantity, cost))
    return [(key, lines, sum((q * cost for _, _, q, cost in lines), Decimal('0')))
            for key, lines in sorted(groups.items())]


def predictive_reorder_point(day, lead, demand_history):
    """Trailing 14 completed operating days, including today's observed demand."""
    from statistics import mean, stdev
    from math import ceil, sqrt
    if len(demand_history) != 14 or any(q < 0 for q in demand_history) or lead <= 0:
        raise ValueError("Invalid predictive replenishment inputs")
    due = delivery_date(day, lead)
    operating_days = sum((day + timedelta(days=i)).weekday() != 6
                         for i in range(1, (due-day).days+1))
    return ceil(mean(demand_history)*operating_days + 1.645*stdev(demand_history)*sqrt(operating_days))


def predictive_plan(rows, history, day):
    groups = defaultdict(list)
    for pid, sku, supplier, code, lead, minimum, cost, reorder, on_hand, inbound, demand in rows:
        point = predictive_reorder_point(day, lead, history[pid])
        position = on_hand + inbound - demand
        if position < point:
            groups[(supplier, code, lead, minimum)].append((pid, sku, point-position, cost))
    return [(key, lines, sum((q*cost for _,_,q,cost in lines), Decimal('0')))
            for key, lines in sorted(groups.items())]


def read_demand_history(c, day, product_ids):
    from datetime import datetime, time
    from zoneinfo import ZoneInfo
    prior = [r[0] for r in c.execute(
        "SELECT operating_date FROM ghost.daily_operations WHERE operating_date < %s ORDER BY operating_date DESC LIMIT 13", (day,))]
    dates = sorted(prior + [day])
    if len(dates) != 14 or any(b != a+timedelta(days=2 if a.weekday()==5 else 1) for a,b in zip(dates,dates[1:])):
        raise RuntimeError("Predictive policy requires 14 consecutive operating days")
    tz = ZoneInfo("America/Chicago")
    start = datetime.combine(dates[0],time.min,tzinfo=tz)
    end = datetime.combine(day+timedelta(days=1),time.min,tzinfo=tz)
    history = {pid:[0]*14 for pid in product_ids}
    positions = {d:i for i,d in enumerate(dates)}
    for pid,d,units in c.execute("""
        SELECT l.product_id,(o.placed_at AT TIME ZONE 'America/Chicago')::date,sum(l.quantity)
        FROM ghost.order_lines l JOIN ghost.orders o USING(order_id)
        WHERE o.placed_at >= %s AND o.placed_at < %s
        GROUP BY 1,2""",(start,end)):
        if d not in positions:
            raise RuntimeError("Unexpected demand date")
        if pid in history:
            history[pid][positions[d]]=units
    return history


def load_plan(c, day=None):
    missing = c.execute('''SELECT count(*) FROM ghost.products p
        LEFT JOIN ghost.reorder_targets r USING(product_id)
        LEFT JOIN ghost.product_suppliers ps ON ps.product_id=p.product_id AND ps.preferred
        LEFT JOIN ghost.suppliers s ON s.supplier_id=ps.supplier_id AND s.status='ACTIVE'
        WHERE p.active AND (r.product_id IS NULL OR s.supplier_id IS NULL)''').fetchone()[0]
    if missing:
        raise RuntimeError(f'{missing} active products lack a reorder target or active preferred supplier')
    rows = c.execute('''WITH stock AS (
        SELECT product_id, sum(on_hand) AS qty FROM ghost.inventory_balance GROUP BY product_id
    ), inbound AS (
        SELECT b.product_id, sum(b.quantity_outstanding) AS qty
        FROM ghost.purchase_line_balance b JOIN ghost.purchase_orders po USING(purchase_order_id)
        WHERE po.status IN ('OPEN','PARTIALLY_RECEIVED') GROUP BY b.product_id
    ), demand AS (
        SELECT l.product_id, sum(l.quantity) AS qty FROM ghost.order_lines l
        JOIN ghost.orders o USING(order_id) WHERE o.status IN ('NEW','BACKORDER') GROUP BY l.product_id
    ) SELECT p.product_id,p.sku,s.supplier_id,s.supplier_code,s.lead_time_days,
        s.minimum_order_usd,p.unit_cost,r.reorder_point,
        coalesce(st.qty,0),coalesce(i.qty,0),coalesce(d.qty,0)
    FROM ghost.products p JOIN ghost.reorder_targets r USING(product_id)
    JOIN ghost.product_suppliers ps ON ps.product_id=p.product_id AND ps.preferred
    JOIN ghost.suppliers s ON s.supplier_id=ps.supplier_id AND s.status='ACTIVE'
    LEFT JOIN stock st ON st.product_id=p.product_id
    LEFT JOIN inbound i ON i.product_id=p.product_id
    LEFT JOIN demand d ON d.product_id=p.product_id
    WHERE p.active ORDER BY p.product_id''').fetchall()
    mode = os.getenv('GHOST_REPLENISHMENT_MODE','static')
    if mode == 'static':
        return plan(rows)
    if mode != 'predictive' or day is None:
        raise RuntimeError('Invalid predictive policy configuration')
    return predictive_plan(rows,read_demand_history(c,day,[r[0] for r in rows]),day)


def create_purchase_orders(c, day):
    """Call inside the daily transaction, after fulfillment, under shared advisory lock."""
    c.execute('SELECT pg_advisory_xact_lock(612006)')
    created = deferred = units = 0
    value = Decimal('0')
    for (supplier, code, lead, minimum), lines, total in load_plan(c,day):
        if total < minimum:
            deferred += 1
            continue
        po = c.execute('''INSERT INTO ghost.purchase_orders
            (po_number,supplier_id,ordered_on,expected_delivery_on)
            VALUES (%s,%s,%s,%s) ON CONFLICT (supplier_id,ordered_on) DO NOTHING
            RETURNING purchase_order_id''',
            (f'PO-{day:%Y%m%d}-{code}',supplier,day,delivery_date(day,lead))).fetchone()
        if po is None:
            continue
        c.executemany('''INSERT INTO ghost.purchase_order_lines
            (purchase_order_id,supplier_id,product_id,quantity_ordered,unit_cost)
            VALUES (%s,%s,%s,%s,%s)''',
            [(po[0],supplier,pid,q,cost) for pid,_,q,cost in lines])
        created += 1
        units += sum(q for _,_,q,_ in lines)
        value += total
    return dict(purchase_orders=created,deferred_suppliers=deferred,units_ordered=units,purchase_value=value)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--preview', action='store_true', required=True)
    args = parser.parse_args()
    with psycopg.connect(os.environ['DATABASE_URL']) as conn, conn.cursor() as c:
        c.execute('SET TRANSACTION ISOLATION LEVEL REPEATABLE READ, READ ONLY')
        day = c.execute('SELECT max(operating_date) FROM ghost.daily_operations').fetchone()[0]
        groups = load_plan(c,day)
        print(f'Purchasing preview as of {day} (no writes)')
        print('Supplier | SKUs | Units | Value | Minimum | Decision')
        for (_,code,lead,minimum),lines,total in groups:
            print(f'{code} | {len(lines)} | {sum(q for _,_,q,_ in lines)} | ${total:,.2f} | ${minimum:,.2f} | '+('ORDER' if total>=minimum else 'DEFER'))
        eligible = [(k,l,t) for k,l,t in groups if t>=k[3]]
        print(f'Candidate SKUs: {sum(len(l) for _,l,_ in groups)}; eligible purchase orders: {len(eligible)}; deferred suppliers: {len(groups)-len(eligible)}; eligible units: {sum(q for _,l,_ in eligible for _,_,q,_ in l)}; eligible value: ${sum((t for _,_,t in eligible),Decimal(0)):,.2f}')


if __name__ == '__main__':
    main()
