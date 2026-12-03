"""One atomic operating day. Requires migration 010 and the imported pilot.
Run: python scripts/simulate_day.py --date YYYY-MM-DD
Receiving, fulfillment and purchasing share one transaction.
Packing/shipping durations and receiving labor are not resource constrained.
"""
import argparse
import os
from collections import defaultdict
from contextlib import contextmanager
from datetime import date, datetime, time, timedelta
from zoneinfo import ZoneInfo
import psycopg
from psycopg.pq import TransactionStatus
from generate_daily_orders import generate
from receive_inventory import receive_due
from inventory_quality import assert_inventory_matches
from cycle_counts import run_cycle_count_audit, persist_planned_counts
from replenishment import create_purchase_orders
from pick_paths import build_network, read_locations, route

TZ = ZoneInfo('America/Chicago')
PILOT = date(2026, 11, 23)


def next_day(day):
    day += timedelta(days=1)
    if day.weekday() == 6:
        day += timedelta(days=1)
    return day


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def load_pending_lines(cursor, pending):
    """Fetch immutable order lines once, preserving original line ordering."""
    if not pending:
        return {}
    ids = [row[0] for row in pending]
    grouped = defaultdict(list)
    for oid, line, product, quantity in cursor.execute(
        'SELECT order_id,order_line_id,product_id,quantity FROM ghost.order_lines '
        'WHERE order_id=ANY(%s::bigint[]) ORDER BY order_id,order_line_id', (ids,)):
        grouped[oid].append((line, product, quantity))
    return grouped


def insert_demand(cursor, demand, bulk=False):
    """Preserve generated order/line sequence; pipeline writes without intermediate reads."""
    order_sql = "INSERT INTO ghost.orders(order_number,customer_id,placed_at,status,channel,currency,simulated) VALUES (%s,%s,%s,'NEW',%s,'USD',true) RETURNING order_id"
    line_sql = 'INSERT INTO ghost.order_lines(order_id,product_id,quantity,unit_price,source_line_code) VALUES (%s,%s,%s,%s,%s)'
    if not bulk:
        for number, customer, channel, placed, lines in demand:
            oid = cursor.execute(order_sql, (number,customer,placed,channel)).fetchone()[0]
            for i,(pid,qty,price) in enumerate(lines,1):
                cursor.execute(line_sql,(oid,pid,qty,price,f'{number}-{i:02d}'))
        return
    if not demand:
        return
    # psycopg executemany uses pipeline mode when supported. RETURNING result sets
    # are in input order, not inferred from sequence arithmetic.
    cursor.executemany(order_sql.replace('RETURNING order_id','RETURNING order_number,order_id'),
                       [(n,c,p,ch) for n,c,ch,p,_ in demand], returning=True)
    ids = {}
    for i,(number,*_) in enumerate(demand):
        row = cursor.fetchone()
        require(row is not None and row[0] == number and cursor.fetchone() is None,
                'Unexpected bulk order RETURNING result')
        ids[number] = row[1]
        require(bool(cursor.nextset()) == (i+1 < len(demand)), 'Unexpected bulk result set count')
    require(len(ids)==len(demand), 'Duplicate demand order number')
    lines = [(ids[n],pid,qty,price,f'{n}-{i:02d}')
             for n,_,_,_,items in demand for i,(pid,qty,price) in enumerate(items,1)]
    if lines:
        cursor.executemany(line_sql,lines)


def insert_fulfillment_events(cursor, number, oid, begin, picked, packed, ship, eid, bulk=False):
    sql = 'INSERT INTO ghost.fulfillment_events VALUES (%s,%s,%s,%s,%s)'
    rows = [(f'{number}-{kind}',oid,kind,at,worker)
            for kind,at,worker in [('ALLOCATED',begin,eid),('PICKED',picked,eid),('PACKED',packed,None),('SHIPPED',ship,None)]]
    if bulk:
        cursor.executemany(sql,rows)
    else:
        for row in rows:
            cursor.execute(sql,row)


class FulfillmentWrites:
    """Stage independent fulfillment writes inside the caller's atomic day.

    Allocation decisions still use the same mutable in-memory stock in order.
    The caller must flush before any database-backed closing reconciliation.
    No commits, retries, or transaction boundaries are introduced here.
    """
    ALLOCATION_SQL = 'INSERT INTO ghost.allocations VALUES (%s,%s,%s,%s)'
    MOVEMENT_SQL = ("INSERT INTO ghost.inventory_movements(product_id,from_location_id,quantity,"
                    "movement_type,occurred_at,reference_type,reference_id) "
                    "VALUES (%s,%s,%s,'SHIP',%s,'DAILY_SHIPMENT',%s)")
    STATUS_SQL = "UPDATE ghost.orders SET status=%s,pending_reason=%s WHERE order_id=%s"
    BATCH_STATUS_SQL = ("UPDATE ghost.orders SET status=%s,pending_reason=%s "
                        "WHERE order_id=ANY(%s::bigint[])")
    CHUNK_SIZE = 1000

    def __init__(self, cursor, bulk=False):
        self.cursor = cursor
        self.bulk = bulk
        self.allocations = []
        self.movements = []
        self.statuses = defaultdict(list)
        self.seen_orders = set()

    def shipment(self, number, ship, allocations, stock):
        units = 0
        for i,(line,pid,lid,q,_) in enumerate(allocations,1):
            a = (line,lid,q,'FULFILLED')
            m = (pid,lid,q,ship,f'{number}-{i:03d}')
            require(q > 0 and stock[pid][lid][0] >= q, 'Invalid shipment stock')
            if self.bulk:
                self.allocations.append(a)
                self.movements.append(m)
                if len(self.allocations) >= self.CHUNK_SIZE:
                    self.flush_inventory()
            else:
                self.cursor.execute(self.ALLOCATION_SQL,a)
                self.cursor.execute(self.MOVEMENT_SQL,m)
            stock[pid][lid][0] -= q
            units += q
        return units

    def status(self, oid, status, reason=None):
        require((status,reason) in (
            ('SHIPPED',None),('BACKORDER','INSUFFICIENT_STOCK'),
            ('BACKORDER','PICKER_OR_CUTOFF')), 'Unexpected fulfillment status')
        require(oid not in self.seen_orders, 'Duplicate fulfillment status')
        self.seen_orders.add(oid)
        if self.bulk:
            self.statuses[status,reason].append(oid)
        else:
            self.cursor.execute(self.STATUS_SQL,(status,reason,oid))
            require(self.cursor.rowcount == 1, 'Missing fulfillment order')

    def flush_inventory(self):
        if not self.allocations:
            return
        require(len(self.allocations)==len(self.movements), 'Unpaired shipment rows')
        self.cursor.executemany(self.ALLOCATION_SQL,self.allocations)
        require(self.cursor.rowcount==len(self.allocations), 'Allocation write count mismatch')
        self.cursor.executemany(self.MOVEMENT_SQL,self.movements)
        require(self.cursor.rowcount==len(self.movements), 'Movement write count mismatch')
        self.allocations.clear()
        self.movements.clear()

    def flush(self):
        self.flush_inventory()
        for (status,reason),ids in self.statuses.items():
            for offset in range(0,len(ids),self.CHUNK_SIZE):
                chunk=ids[offset:offset+self.CHUNK_SIZE]
                self.cursor.execute(self.BATCH_STATUS_SQL,(status,reason,chunk))
                require(self.cursor.rowcount==len(chunk), 'Status write count mismatch')
        self.statuses.clear()


@contextmanager
def daily_cursor(connection=None):
    """Retain one atomic commit per day, even on a reused direct session."""
    if connection is None:
        with psycopg.connect(os.environ['DATABASE_URL']) as conn, conn.cursor() as cursor:
            yield cursor
        return
    require(connection.autocommit and connection.info.transaction_status == TransactionStatus.IDLE,
            'Reused daily connection must be idle and autocommit enabled')
    with connection.transaction():
        with connection.cursor() as cursor:
            yield cursor


def run(day, *, historical_opening=None, scenario_seed=None, demand_multiplier=1.0,
        connection=None, route_cache=None):
    if historical_opening is not None and (historical_opening.weekday() == 6 or day < historical_opening):
        raise ValueError('Invalid historical operating date')
    with daily_cursor(connection) as c:
        c.execute('SELECT pg_advisory_xact_lock(612006)')
        c.execute('LOCK TABLE ghost.inventory_movements, ghost.orders, ghost.purchase_orders, ghost.purchase_order_lines, ghost.inbound_receipts IN SHARE ROW EXCLUSIVE MODE')
        if c.execute('SELECT 1 FROM ghost.daily_operations WHERE operating_date=%s', (day,)).fetchone():
            return f'{day}: already processed; no changes made.'
        last = c.execute('SELECT max(operating_date) FROM ghost.daily_operations').fetchone()[0]
        if historical_opening is None:
            require(c.execute("SELECT 1 FROM ghost.pilot_imports WHERE batch_id='pilot-2026-11-23'").fetchone(), 'Import pilot first')
            last = last or PILOT
        else:
            require(not c.execute('SELECT 1 FROM ghost.pilot_imports LIMIT 1').fetchone(), 'Historical replay cannot use a production pilot')
            first = c.execute('SELECT min(operating_date) FROM ghost.daily_operations').fetchone()[0]
            require(first is None or first == historical_opening, 'Historical opening date mismatch')
        expected = next_day(last) if last is not None else historical_opening
        require(day == expected, f'Next operating date is {expected}')
        start = datetime.combine(day, time(6), tzinfo=TZ)
        close = datetime.combine(day, time(22), tzinfo=TZ)
        require(not c.execute("SELECT 1 FROM ghost.orders WHERE status NOT IN ('NEW','BACKORDER','SHIPPED','CANCELLED') LIMIT 1").fetchone(), 'Unexpected in-progress order')
        require(not c.execute('SELECT 1 FROM ghost.orders WHERE placed_at >= %s LIMIT 1', (start,)).fetchone(), 'Future orders already exist')
        opening = c.execute("SELECT coalesce(sum(on_hand),0) FROM ghost.inventory_balance").fetchone()[0]
        prior = c.execute("SELECT closing_inventory,closing_backlog FROM ghost.daily_operations WHERE operating_date=%s",(last,)).fetchone()
        if historical_opening is not None and last is None:
            require(opening > 0, 'Historical opening inventory is required')
            require(not c.execute("SELECT 1 FROM ghost.inventory_movements WHERE reference_type IS DISTINCT FROM 'INITIAL_RECEIPT' LIMIT 1").fetchone(), 'Opening ledger contains non-initial movements')
            require(not c.execute('SELECT 1 FROM ghost.orders LIMIT 1').fetchone(), 'Historical opening requires no orders')
            prior = (opening, 0)
        require(prior is not None and opening == prior[0], "Opening inventory differs from previous close")
        inbound = receive_due(c, day)
        stock = defaultdict(dict)
        for pid, lid, q, code in c.execute('SELECT b.product_id,b.location_id,b.on_hand,l.location_code FROM ghost.inventory_balance b JOIN ghost.locations l USING(location_id) ORDER BY b.product_id,l.location_code'):
            require(q >= 0, 'Negative opening stock')
            stock[pid][lid] = [q, code]
        require(sum(v[0] for locs in stock.values() for v in locs.values()) == opening + inbound["units_received"], "Receiving snapshot mismatch")
        backlog = c.execute("SELECT count(*) FROM ghost.orders WHERE status IN ('NEW','BACKORDER')").fetchone()[0]
        require(backlog == prior[1], "Opening backlog differs from previous close")
        customers = c.execute("SELECT customer_id,channel FROM ghost.customers WHERE status='ACTIVE' ORDER BY customer_id").fetchall()
        products = c.execute('SELECT product_id,retail_price FROM ghost.products WHERE active ORDER BY product_id').fetchall()
        demand = generate(day, customers, products, TZ, scenario_seed=scenario_seed, demand_multiplier=demand_multiplier)
        bulk_mode = os.getenv('GHOST_BULK_WRITES','0')
        require(bulk_mode in ('0','1'), 'Invalid bulk write mode')
        insert_demand(c,demand,bulk=bulk_mode=='1')
        if route_cache is None:
            graph, coords, _ = build_network(read_locations())
        workers = {}
        for eid, ss, se in c.execute("SELECT employee_id,shift_start,shift_end FROM ghost.employees WHERE department='Picking' AND status='ACTIVE' ORDER BY employee_id"):
            a = max(start, datetime.combine(day,ss,tzinfo=TZ))
            b = min(close, datetime.combine(day,se,tzinfo=TZ))
            if a < b:
                workers[eid] = [a,b]
        require(workers, 'No active pickers with valid same-day shifts')
        shipped = units = 0
        pending = c.execute("SELECT order_id,order_number,placed_at FROM ghost.orders WHERE status IN ('NEW','BACKORDER') AND placed_at < %s ORDER BY placed_at,order_id", (close,)).fetchall()
        batch_mode = os.getenv('GHOST_BATCH_ORDER_LINES', '0')
        require(batch_mode in ('0', '1'), 'Invalid batch order-line mode')
        grouped_lines = load_pending_lines(c, pending) if batch_mode == '1' else None
        writes = FulfillmentWrites(c,bulk=bulk_mode=='1')
        for oid, number, placed in pending:
            lines = grouped_lines.get(oid, []) if grouped_lines is not None else c.execute('SELECT order_line_id,product_id,quantity FROM ghost.order_lines WHERE order_id=%s ORDER BY order_line_id',(oid,)).fetchall()
            require(lines, 'Order has no lines')
            allocations = []
            reserved = defaultdict(int)
            complete = True
            for line,pid,qty in lines:
                need = qty
                for lid,(q,code) in stock[pid].items():
                    take = min(need,q-reserved[pid,lid])
                    if take > 0:
                        allocations.append((line,pid,lid,take,code))
                        reserved[pid,lid] += take
                        need -= take
                    if not need:
                        break
                if need:
                    complete = False
                    break
            if not complete:
                writes.status(oid,'BACKORDER','INSUFFICIENT_STOCK')
                continue
            codes = [a[4] for a in allocations]
            trip = route_cache.tour(codes) if route_cache is not None else route(graph,coords,codes,optimize=True)
            distance = float(trip['distance_ft'])
            pick_minutes = max(1,len(allocations)*1.5) + distance/240
            duration = timedelta(minutes=pick_minutes)
            options = []
            for eid,(available,end) in workers.items():
                begin = max(start,placed,available)
                picked = begin + duration
                if picked <= end and picked + timedelta(minutes=12) <= close:
                    options.append((begin,eid,picked))
            if not options:
                writes.status(oid,'BACKORDER','PICKER_OR_CUTOFF')
                continue
            begin,eid,picked = min(options)
            workers[eid][0] = picked
            packed = picked + timedelta(minutes=5)
            ship = packed + timedelta(minutes=7)
            c.execute('INSERT INTO ghost.pick_tasks VALUES (%s,%s,%s,%s,%s,%s,%s)',(f'{number}-PICK',oid,eid,'COMPLETED',round(distance,2),round(pick_minutes,2),'NEAREST_NEIGHBOR_CONCEPTUAL'))
            insert_fulfillment_events(c,number,oid,begin,picked,packed,ship,eid,bulk=bulk_mode=='1')
            units += writes.shipment(number,ship,allocations,stock)
            writes.status(oid,'SHIPPED')
            shipped += 1
        writes.flush()
        closing, negatives = c.execute('SELECT coalesce(sum(on_hand),0),count(*) FILTER (WHERE on_hand<0) FROM ghost.inventory_balance').fetchone()
        remaining = c.execute("SELECT count(*) FROM ghost.orders WHERE status IN ('NEW','BACKORDER')").fetchone()[0]
        require(negatives==0 and closing==opening+inbound["units_received"]-units, 'Inventory reconciliation failed')
        require(backlog+len(demand)==shipped+remaining,'Order reconciliation failed')
        reuse_reads = os.getenv('GHOST_REUSE_DAILY_READS','0')
        require(reuse_reads in ('0','1'), 'Invalid daily read reuse mode')
        closing_rows = c.execute('SELECT product_id,location_id,on_hand FROM ghost.inventory_balance').fetchall() if reuse_reads=='1' else None
        assert_inventory_matches(c, {(p,l):v[0] for p,locs in stock.items() for l,v in locs.items()},rows=closing_rows)
        # Daily ICQA selection is deterministic and read-only. Physical observations
        # are not invented; selected locations remain PLANNED until counted.
        icqa_plan = run_cycle_count_audit(
            closing_rows if closing_rows is not None else [(p, l, q) for p, l, q in c.execute(
                'SELECT product_id,location_id,on_hand FROM ghost.inventory_balance')],
            day)
        if os.getenv('GHOST_ICQA_PERSIST', '0') == '1':
            persist_planned_counts(c, day, icqa_plan)
        purchasing = create_purchase_orders(c, day)
        po_totals = c.execute("""SELECT count(DISTINCT po.purchase_order_id),coalesce(sum(l.quantity_ordered),0),coalesce(sum(l.quantity_ordered*l.unit_cost),0)
            FROM ghost.purchase_orders po JOIN ghost.purchase_order_lines l USING(purchase_order_id)
            WHERE po.ordered_on=%s""", (day,)).fetchone()
        require(po_totals == (purchasing['purchase_orders'],purchasing['units_ordered'],purchasing['purchase_value']), 'Purchasing reconciliation failed')
        c.execute("""INSERT INTO ghost.daily_operations
            (operating_date,opening_inventory,opening_backlog,new_orders,shipped_orders,shipped_units,closing_backlog,closing_inventory,
             units_received,units_deferred_receiving,purchase_orders_created,units_ordered,purchase_value,suppliers_deferred)
             VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s)""",
            (day,opening,backlog,len(demand),shipped,units,remaining,closing,inbound['units_received'],inbound['units_deferred'],
             purchasing['purchase_orders'],purchasing['units_ordered'],purchasing['purchase_value'],purchasing['deferred_suppliers']))
    return f'{day}: {len(icqa_plan)} ICQA cycle counts planned; {len(demand)} new orders, {shipped} shipped, {remaining} backlog, {units} units shipped, {closing} inventory remaining; {inbound["units_received"]} units received, {purchasing["purchase_orders"]} purchase orders created, {purchasing["units_ordered"]} units ordered.'


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--date',required=True,type=date.fromisoformat)
    print(run(parser.parse_args().date))
