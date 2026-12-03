import random
import sys
import unittest
from contextlib import contextmanager
from datetime import date
from pathlib import Path
from time import perf_counter
from unittest.mock import MagicMock,patch
from psycopg.pq import TransactionStatus
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"scripts"))
from pick_paths import build_network,read_locations,route,RouteDistanceCache
from simulate_day import daily_cursor
from inventory_quality import assert_inventory_matches
from cycle_counts import run_cycle_count_audit

class ReplayOverheadTests(unittest.TestCase):
    def test_cached_routes_match_reference(self):
        graph,coords,_=build_network(read_locations())
        cache=RouteDistanceCache(graph,coords)
        rng=random.Random(20251201)
        codes=sorted(coords)
        tours=[[],[codes[0],codes[0]],codes[:5]]
        tours += [rng.choices(codes,k=rng.randrange(1,10)) for _ in range(100)]
        start=perf_counter()
        reference=[route(graph,coords,t,optimize=True) for t in tours]
        old_time=perf_counter()-start
        start=perf_counter()
        for t,expected in zip(tours,reference):
            actual=cache.tour(t)
            self.assertEqual(actual["distance_ft"],expected["distance_ft"])
            self.assertEqual(actual["pick_sequence"],expected["pick_sequence"])
        cold=perf_counter()-start
        origins=len(cache.distances)
        start=perf_counter()
        for t,expected in zip(tours,reference):
            self.assertEqual(cache.tour(t)["distance_ft"],expected["distance_ft"])
        warm=perf_counter()-start
        self.assertEqual(len(cache.distances),origins)
        print("ROUTE_CACHE_BENCHMARK",dict(tours=len(tours),origins=origins,reference=round(old_time,4),cold=round(cold,4),warm=round(warm,4)),flush=True)
    def test_unknown_location_and_disconnected_route(self):
        graph,coords,_=build_network(read_locations())
        cache=RouteDistanceCache(graph,coords)
        with self.assertRaisesRegex(KeyError,"Unknown location"):
            cache.tour(["INVALID"])
        with self.assertRaisesRegex(ValueError,"Disconnected"):
            cache.distance((140,25),(-1,-1))
    def test_reused_session_transaction_boundaries(self):
        events=[]
        conn=MagicMock()
        conn.autocommit=True
        conn.info.transaction_status=TransactionStatus.IDLE
        cursor=object()
        @contextmanager
        def transaction():
            events.append("begin")
            try:yield
            except Exception:
                events.append("rollback")
                raise
            else:events.append("commit")
        @contextmanager
        def open_cursor():yield cursor
        conn.transaction.side_effect=transaction
        conn.cursor.side_effect=open_cursor
        with daily_cursor(conn) as c:self.assertIs(c,cursor)
        with self.assertRaisesRegex(RuntimeError,"failed day"):
            with daily_cursor(conn):raise RuntimeError("failed day")
        with daily_cursor(conn) as c:self.assertIs(c,cursor)
        self.assertEqual(events,["begin","commit","begin","rollback","begin","commit"])
        conn.close.assert_not_called()
    def test_nonidle_or_nonautocommit_rejected(self):
        conn=MagicMock()
        for auto,status in ((True,TransactionStatus.INTRANS),(False,TransactionStatus.IDLE)):
            conn.autocommit=auto
            conn.info.transaction_status=status
            with self.assertRaisesRegex(RuntimeError,"idle"):
                with daily_cursor(conn):pass
        conn.transaction.assert_not_called()
    def test_snapshot_reuse_preserves_validation_and_icqa(self):
        c=MagicMock()
        rows=[(1,2,5),(3,4,0),(1,6,2)]
        expected={(p,l):q for p,l,q in rows}
        assert_inventory_matches(c,expected,rows=rows)
        c.execute.assert_not_called()
        self.assertEqual(run_cycle_count_audit(rows,date(2025,12,31)),
                         run_cycle_count_audit(list(reversed(rows)),date(2025,12,31)))
        with self.assertRaisesRegex(RuntimeError,"Duplicate"):
            assert_inventory_matches(c,expected,rows=rows+rows[:1])
        with self.assertRaisesRegex(RuntimeError,"Fractional"):
            assert_inventory_matches(c,expected,rows=[(1,2,0.5)])
        c.execute.return_value.fetchone.return_value=None
        with self.assertRaisesRegex(RuntimeError,"Inventory variance"):
            assert_inventory_matches(c,expected,rows=[])
