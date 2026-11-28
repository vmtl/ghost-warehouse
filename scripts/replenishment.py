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


def load_plan(c):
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
    return plan(rows)


def create_purchase_orders(c, day):
    """Call inside the daily transaction, after fulfillment, under shared advisory lock."""
    c.execute('SELECT pg_advisory_xact_lock(612006)')
    created = deferred = units = 0
    value = Decimal('0')
    for (supplier, code, lead, minimum), lines, total in load_plan(c):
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
        groups = load_plan(c)
        print(f'Purchasing preview as of {day} (no writes)')
        print('Supplier | SKUs | Units | Value | Minimum | Decision')
        for (_,code,lead,minimum),lines,total in groups:
            print(f'{code} | {len(lines)} | {sum(q for _,_,q,_ in lines)} | ${total:,.2f} | ${minimum:,.2f} | '+('ORDER' if total>=minimum else 'DEFER'))
        eligible = [(k,l,t) for k,l,t in groups if t>=k[3]]
        print(f'Candidate SKUs: {sum(len(l) for _,l,_ in groups)}; eligible purchase orders: {len(eligible)}; deferred suppliers: {len(groups)-len(eligible)}; eligible units: {sum(q for _,l,_ in eligible for _,_,q,_ in l)}; eligible value: ${sum((t for _,_,t in eligible),Decimal(0)):,.2f}')


if __name__ == '__main__':
    main()
