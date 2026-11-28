"""One-time procurement initialization at the close of the first operating day."""
import os
from datetime import date
import psycopg
from replenishment import create_purchase_orders

DAY = date(2026, 11, 24)


def main():
    with psycopg.connect(os.environ['DATABASE_URL']) as conn, conn.cursor() as c:
        c.execute('SELECT pg_advisory_xact_lock(612006)')
        c.execute('LOCK TABLE ghost.inventory_movements, ghost.orders, ghost.purchase_orders, ghost.purchase_order_lines, ghost.inbound_receipts IN SHARE ROW EXCLUSIVE MODE')
        last = c.execute('SELECT max(operating_date) FROM ghost.daily_operations').fetchone()[0]
        if last != DAY:
            raise RuntimeError(f'Initialization requires last operating date {DAY}; found {last}')
        existing = c.execute('SELECT count(*) FROM ghost.purchase_orders').fetchone()[0]
        if existing:
            print(f'Purchase orders already exist ({existing}); no changes made.')
            return
        before = c.execute('SELECT coalesce(sum(on_hand),0) FROM ghost.inventory_balance').fetchone()[0]
        result = create_purchase_orders(c, DAY)
        count, units, value = c.execute('''SELECT count(DISTINCT po.purchase_order_id), coalesce(sum(l.quantity_ordered),0), coalesce(sum(l.quantity_ordered*l.unit_cost),0)
            FROM ghost.purchase_orders po JOIN ghost.purchase_order_lines l USING(purchase_order_id)
            WHERE po.ordered_on=%s''', (DAY,)).fetchone()
        after = c.execute('SELECT coalesce(sum(on_hand),0) FROM ghost.inventory_balance').fetchone()[0]
        if (count, units, value) != (result['purchase_orders'], result['units_ordered'], result['purchase_value']) or before != after:
            raise RuntimeError('Procurement reconciliation failed; transaction rolled back')
    print(f'{DAY}: committed {count} purchase orders, {units} units, ${value:,.2f}; on-hand inventory unchanged ({after}).')


if __name__ == '__main__':
    main()
