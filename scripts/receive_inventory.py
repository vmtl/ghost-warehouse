"""Due purchase order receiving with conservative storage placement.
CLI previews only. receive_due(cursor, day) is for the atomic daily pipeline.
"""
import argparse
import os
from collections import defaultdict, deque
from bisect import insort
from functools import lru_cache
from heapq import heapify, heappop, heappush
from datetime import date, datetime, time
from decimal import Decimal
from itertools import permutations
from zoneinfo import ZoneInfo

TZ = ZoneInfo('America/Chicago')


def capacity(product, slot, *, allow_rotation=False):
    """Product: (weight, length, width, height); slot: (units, weight, L,W,H,volume)."""
    if any(x is None or Decimal(x) <= 0 for x in (*product, *slot)):
        return 0
    weight, pl, pw, ph = map(Decimal, product)
    units, limit, ll, lw, lh, volume = map(Decimal, slot)
    orientations = set(permutations((pl, pw, ph))) if allow_rotation else {(pl, pw, ph)}
    grid = max(int(ll // a) * int(lw // b) * int(lh // c)
               for a, b, c in orientations)
    return min(int(units), int(limit // weight), grid,
               int(volume * 1000000 // (pl * pw * ph)))


def build_plan(lines, slots, balances, *, allow_rotation=False, demand_by_product=None):
    """Plan against a private snapshot; no mixing SKUs or use of secure slots.
    lines: (line_id, po_id, product_id, outstanding, weight,L,W,H).
    slots: (location_id, code, units, weight,L,W,H,volume,priority).
    balances: (product_id,location_id,on_hand).
    """
    occupied = defaultdict(dict)
    for pid, lid, qty in balances:
        if qty < 0:
            raise RuntimeError('Negative stock before receiving')
        if qty:
            occupied[lid][pid] = int(qty)
    ordered_slots = sorted(slots, key=lambda s: (s[-1], s[1]))
    placements = []
    deferred = 0
    # Optimized mode favors SKUs with existing unfilled customer demand.
    # Stable sorting preserves purchase-order chronology for equal demand.
    if demand_by_product is not None:
        lines = sorted(lines, key=lambda r: -min(int(r[3]), max(0, int(demand_by_product.get(r[2], 0)))))
    for line_id, po_id, pid, outstanding, *product in lines:
        need = int(outstanding)
        if need <= 0:
            raise RuntimeError('Invalid outstanding purchase quantity')
        existing = [s for s in ordered_slots if set(occupied.get(s[0], {})) == {pid}]
        empty = [s for s in ordered_slots if not occupied.get(s[0])]
        for slot in existing + empty:
            lid = slot[0]
            current = occupied[lid].get(pid, 0)
            room = max(0, capacity(product, slot[2:8], allow_rotation=allow_rotation) - current)
            take = min(need, room)
            if take:
                placements.append((line_id, po_id, pid, lid, take))
                occupied[lid][pid] = current + take
                need -= take
            if not need:
                break
        deferred += need
    return placements, deferred


def build_plan_indexed(lines, slots, balances, *, allow_rotation=False, demand_by_product=None):
    """Same placement policy, indexed by SKU and immutable slot capacity signature.

    Rank is the original priority/code ordering. Existing single-SKU slots
    always precede empty slots. Empty slots only become occupied during receipt
    planning, so per-signature queues can discard their heads permanently.
    """
    ordered = sorted(slots, key=lambda s: (s[-1], s[1]))
    # The database has unique location IDs. Preserve reference behavior for
    # arbitrary callers with repeated IDs, rather than indexing ambiguously.
    if len({s[0] for s in ordered}) != len(ordered):
        return build_plan(lines, ordered, balances, allow_rotation=allow_rotation,
                          demand_by_product=demand_by_product)
    occupied = defaultdict(dict)
    for pid, lid, qty in balances:
        if qty < 0:
            raise RuntimeError('Negative stock before receiving')
        if qty:
            occupied[lid][pid] = int(qty)
    signatures = [tuple(s[2:8]) for s in ordered]
    existing = defaultdict(list)
    empty = defaultdict(deque)
    for rank, slot in enumerate(ordered):
        products = occupied.get(slot[0], {})
        if not products:
            empty[signatures[rank]].append(rank)
        elif len(products) == 1:
            existing[next(iter(products))].append(rank)

    @lru_cache(maxsize=65536)
    def limit(product, signature):
        return capacity(product, signature, allow_rotation=allow_rotation)

    if demand_by_product is not None:
        lines = sorted(lines, key=lambda r: -min(int(r[3]), max(0, int(demand_by_product.get(r[2], 0)))))
    placements = []
    deferred = 0
    for line_id, po_id, pid, outstanding, *product in lines:
        need = int(outstanding)
        if need <= 0:
            raise RuntimeError('Invalid outstanding purchase quantity')
        product = tuple(product)

        def place(rank):
            nonlocal need
            lid = ordered[rank][0]
            current = occupied[lid].get(pid, 0)
            room = max(0, limit(product, signatures[rank]) - current)
            take = min(need, room)
            if take:
                placements.append((line_id, po_id, pid, lid, take))
                occupied[lid][pid] = current + take
                need -= take
            return take

        for rank in existing[pid]:
            place(rank)
            if not need:
                break
        if need:
            # Only capacity-compatible groups enter the heap. The minimum
            # rank across group heads is the first compatible empty slot in
            # the original total ordering, regardless of group insertion order.
            candidates = [(ranks[0], group_no, signature)
                          for group_no, (signature, ranks) in enumerate(empty.items())
                          if ranks and limit(product, signature) > 0]
            heapify(candidates)
            while need and candidates:
                rank, group_no, signature = heappop(candidates)
                ranks = empty[signature]
                if ranks.popleft() != rank or not place(rank):
                    raise RuntimeError('Receiving slot index out of sync')
                insort(existing[pid], rank)
                if ranks:
                    heappush(candidates, (ranks[0], group_no, signature))
        deferred += need
    return placements, deferred


def load_plan(c, day):
    lines = c.execute('''SELECT b.purchase_order_line_id,b.purchase_order_id,b.product_id,
        b.quantity_outstanding,p.weight_kg,p.package_length_cm,p.package_width_cm,p.package_height_cm
        FROM ghost.purchase_line_balance b JOIN ghost.purchase_orders po USING(purchase_order_id)
        JOIN ghost.products p USING(product_id)
        WHERE po.status IN ('OPEN','PARTIALLY_RECEIVED') AND po.expected_delivery_on <= %s
        AND b.quantity_outstanding > 0
        ORDER BY po.expected_delivery_on,po.purchase_order_id,b.purchase_order_line_id''',(day,)).fetchall()
    slots = c.execute('''SELECT l.location_id,l.location_code,l.capacity_units,l.max_weight_kg,
        l.length_cm,l.width_cm,l.height_cm,l.capacity_volume_m3,coalesce(l.pick_priority,5)
        FROM ghost.locations l JOIN ghost.zones z USING(zone_id)
        WHERE l.active AND NOT l.secure AND z.zone_type='STORAGE' ''').fetchall()
    balances = c.execute('SELECT product_id,location_id,on_hand FROM ghost.inventory_balance').fetchall()
    mode = os.environ.get('GHOST_RECEIVING_MODE', 'control')
    if mode not in ('control', 'optimized'):
        raise RuntimeError('Invalid GHOST_RECEIVING_MODE')
    demand = None
    if mode == 'optimized':
        # Only pre-existing backlog is observable before 06:00 receiving.
        # Do not use orders generated later in the operating day.
        opening = datetime.combine(day, time(6), tzinfo=TZ)
        demand = dict(c.execute('''SELECT ol.product_id, sum(ol.quantity)::bigint
            FROM ghost.order_lines ol JOIN ghost.orders o USING(order_id)
            WHERE o.status IN ('NEW','BACKORDER') AND o.placed_at < %s
            GROUP BY ol.product_id''', (opening,)).fetchall())
    indexed = os.environ.get('GHOST_INDEXED_RECEIVING', '0')
    if indexed not in ('0', '1'):
        raise RuntimeError('Invalid GHOST_INDEXED_RECEIVING')
    planner = build_plan_indexed if indexed == '1' else build_plan
    placements, deferred = planner(lines, slots, balances,
        allow_rotation=(mode == 'optimized'), demand_by_product=demand)
    return lines, placements, deferred


RECEIPT_MOVEMENT_SQL = """INSERT INTO ghost.inventory_movements
    (product_id,to_location_id,quantity,movement_type,occurred_at,reference_type,reference_id)
    VALUES (%s,%s,%s,'RECEIPT',%s,'PURCHASE_RECEIPT',%s) RETURNING movement_id"""
RECEIPT_SQL = """INSERT INTO ghost.inbound_receipts
    (receipt_code,purchase_order_line_id,product_id,location_id,quantity_received,received_at,movement_id)
    VALUES (%s,%s,%s,%s,%s,%s,%s)"""
PO_STATUS_SQL = "UPDATE ghost.purchase_orders SET status=%s WHERE purchase_order_id=%s"
RECEIVING_CHUNK = 1000


def persist_receipts(c, day, stamp, placements, *, bulk=False):
    """Keep movement ordering and pair every receipt with its returned ID."""
    received = 0
    if not bulk:
        for line, po, pid, lid, qty in placements:
            code = f'RCV-{day:%Y%m%d}-{line}-{lid}'
            movement = c.execute(RECEIPT_MOVEMENT_SQL,(pid,lid,qty,stamp,code)).fetchone()[0]
            c.execute(RECEIPT_SQL,(code,line,pid,lid,qty,stamp,movement))
            received += qty
        return received
    for offset in range(0,len(placements),RECEIVING_CHUNK):
        chunk = placements[offset:offset+RECEIVING_CHUNK]
        rows = [(f'RCV-{day:%Y%m%d}-{line}-{lid}',line,pid,lid,qty)
                for line,po,pid,lid,qty in chunk]
        c.executemany(RECEIPT_MOVEMENT_SQL.replace('RETURNING movement_id','RETURNING reference_id,movement_id'),
                      [(pid,lid,qty,stamp,code) for code,line,pid,lid,qty in rows],returning=True)
        receipts = []
        for i,(code,line,pid,lid,qty) in enumerate(rows):
            result = c.fetchone()
            if result is None or result[0] != code or c.fetchone() is not None:
                raise RuntimeError('Unexpected receipt movement RETURNING result')
            receipts.append((code,line,pid,lid,qty,stamp,result[1]))
            if bool(c.nextset()) != (i+1<len(rows)):
                raise RuntimeError('Unexpected receipt movement result set count')
            received += qty
        c.executemany(RECEIPT_SQL,receipts)
        if c.rowcount != len(receipts):
            raise RuntimeError('Receipt write count mismatch')
    return received


def purchase_status(outstanding, received):
    return 'RECEIVED' if outstanding == 0 else 'PARTIALLY_RECEIVED' if received else 'OPEN'


def update_purchase_statuses(c, lines, *, bulk=False):
    ids = sorted({r[1] for r in lines})
    if not bulk:
        for po in ids:
            outstanding, total_received = c.execute("""SELECT sum(quantity_outstanding),sum(quantity_received)
                FROM ghost.purchase_line_balance WHERE purchase_order_id=%s""",(po,)).fetchone()
            c.execute(PO_STATUS_SQL,(purchase_status(outstanding,total_received),po))
        return
    for offset in range(0,len(ids),RECEIVING_CHUNK):
        chunk = ids[offset:offset+RECEIVING_CHUNK]
        totals = c.execute("""SELECT purchase_order_id,sum(quantity_outstanding),sum(quantity_received)
            FROM ghost.purchase_line_balance WHERE purchase_order_id=ANY(%s::bigint[])
            GROUP BY purchase_order_id ORDER BY purchase_order_id""",(chunk,)).fetchall()
        if [r[0] for r in totals] != chunk:
            raise RuntimeError('Purchase status aggregation coverage mismatch')
        groups = defaultdict(list)
        for po,outstanding,received in totals:
            groups[purchase_status(outstanding,received)].append(po)
        for status,po_ids in groups.items():
            c.execute("UPDATE ghost.purchase_orders SET status=%s WHERE purchase_order_id=ANY(%s::bigint[])",
                      (status,po_ids))
            if c.rowcount != len(po_ids):
                raise RuntimeError('Purchase status write count mismatch')


def receive_due(c, day):
    """Caller owns the transaction; invoke before daily demand/fulfillment."""
    if day.weekday() == 6:
        raise ValueError('Sunday is not an operating day')
    c.execute('SELECT pg_advisory_xact_lock(612006)')
    c.execute('LOCK TABLE ghost.inventory_movements, ghost.purchase_orders, ghost.purchase_order_lines, ghost.inbound_receipts IN SHARE ROW EXCLUSIVE MODE')
    opening = c.execute('SELECT coalesce(sum(on_hand),0) FROM ghost.inventory_balance').fetchone()[0]
    lines, placements, deferred = load_plan(c, day)
    stamp = datetime.combine(day,time(6),tzinfo=TZ)
    bulk_mode = os.environ.get('GHOST_BULK_WRITES','0')
    if bulk_mode not in ('0','1'):
        raise RuntimeError('Invalid GHOST_BULK_WRITES')
    received = persist_receipts(c,day,stamp,placements,bulk=bulk_mode=='1')
    update_purchase_statuses(c,lines,bulk=bulk_mode=='1')
    closing, negatives = c.execute('SELECT coalesce(sum(on_hand),0),count(*) FILTER (WHERE on_hand<0) FROM ghost.inventory_balance').fetchone()
    if closing != opening + received or negatives or received+deferred != sum(int(r[3]) for r in lines):
        raise RuntimeError('Receiving reconciliation failed')
    if c.execute('SELECT 1 FROM ghost.purchase_line_balance WHERE quantity_outstanding < 0 LIMIT 1').fetchone():
        raise RuntimeError('Over-receipt detected')
    return dict(units_received=received,units_deferred=deferred,receipt_rows=len(placements))


def main():
    import psycopg
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--preview',action='store_true',required=True)
    parser.add_argument('--date',required=True,type=date.fromisoformat)
    args = parser.parse_args()
    if args.date.weekday() == 6:
        parser.error('Sunday is not an operating day')
    with psycopg.connect(os.environ['DATABASE_URL']) as conn, conn.cursor() as c:
        c.execute('SET TRANSACTION ISOLATION LEVEL REPEATABLE READ, READ ONLY')
        last = c.execute('SELECT max(operating_date) FROM ghost.daily_operations').fetchone()[0]
        if last is not None and args.date <= last:
            parser.error('Preview date must follow the last completed day')
        lines, placements, deferred = load_plan(c,args.date)
        print(f'{args.date}: receiving preview using current stock (no writes; last completed day {last})')
        print(f'Due purchase orders: {len({r[1] for r in lines})}')
        print(f'Due purchase lines: {len(lines)}')
        print(f'Due units: {sum(int(r[3]) for r in lines)}')
        print(f'Units placeable: {sum(r[4] for r in placements)}')
        print(f'Units deferred: {deferred}')
        print(f'Receipt rows: {len(placements)}')
        print(f'Distinct storage locations: {len({r[3] for r in placements})}')


if __name__ == '__main__':
    main()
