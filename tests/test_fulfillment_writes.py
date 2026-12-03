import sys
import unittest
from pathlib import Path
from unittest.mock import MagicMock
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"scripts"))
from simulate_day import FulfillmentWrites

class RecordingCursor:
    def __init__(self):
        self.rows=[]
        self.calls=[]
        self.rowcount=0
    def execute(self,sql,args):
        self.calls.append(("execute",sql))
        if "ANY" in sql:
            status,reason,ids=args
            self.rows.extend((FulfillmentWrites.STATUS_SQL,(status,reason,oid)) for oid in ids)
            self.rowcount=len(ids)
        else:
            self.rows.append((sql,args))
            self.rowcount=1
        return self
    def executemany(self,sql,args):
        self.calls.append(("executemany",sql))
        self.rows.extend((sql,a) for a in args)
        self.rowcount=len(args)

class FulfillmentWritesTests(unittest.TestCase):
    def simulate(self,bulk):
        c=RecordingCursor()
        w=FulfillmentWrites(c,bulk=bulk)
        w.CHUNK_SIZE=2
        stock={3:{4:[8,"A"],5:[3,"B"]},7:{8:[4,"C"]}}
        self.assertEqual(w.shipment("ORD-A",123,[(11,3,4,2,"A"),(11,3,5,3,"B")],stock),5)
        w.status(100,"SHIPPED")
        w.status(101,"BACKORDER","INSUFFICIENT_STOCK")
        w.status(102,"BACKORDER","PICKER_OR_CUTOFF")
        self.assertEqual(w.shipment("ORD-B",124,[(12,3,4,4,"A"),(13,7,8,2,"C")],stock),6)
        w.status(103,"SHIPPED")
        w.status(104,"BACKORDER","INSUFFICIENT_STOCK")
        w.status(105,"BACKORDER","INSUFFICIENT_STOCK")
        w.flush()
        before=list(c.rows)
        w.flush()
        self.assertEqual(before,c.rows)
        return c,stock

    def test_same_rows_and_stock(self):
        legacy,s1=self.simulate(False)
        bulk,s2=self.simulate(True)
        self.assertCountEqual(legacy.rows,bulk.rows)
        self.assertEqual(s1,s2)
        self.assertEqual(s2[3][4][0],2)
        self.assertEqual(s2[3][5][0],0)
        self.assertEqual(s2[7][8][0],2)
        for sql in (FulfillmentWrites.ALLOCATION_SQL,FulfillmentWrites.MOVEMENT_SQL):
            self.assertEqual([r for r in legacy.rows if r[0]==sql],
                             [r for r in bulk.rows if r[0]==sql])
        self.assertLess(len(bulk.calls),len(legacy.calls))
    def test_status_is_deferred_until_flush(self):
        c=RecordingCursor();w=FulfillmentWrites(c,True)
        w.status(1,"BACKORDER","INSUFFICIENT_STOCK")
        w.status(2,"BACKORDER","INSUFFICIENT_STOCK")
        self.assertEqual(c.rows,[])
        w.flush()
        self.assertEqual(len(c.calls),1)
        self.assertEqual(len(c.rows),2)
    def test_duplicate_status_rejected(self):
        w=FulfillmentWrites(RecordingCursor(),True)
        w.status(1,"SHIPPED")
        with self.assertRaisesRegex(RuntimeError,"Duplicate"):
            w.status(1,"BACKORDER","INSUFFICIENT_STOCK")
    def test_invalid_status_rejected(self):
        w=FulfillmentWrites(RecordingCursor(),True)
        with self.assertRaisesRegex(RuntimeError,"Unexpected"):
            w.status(1,"SHIPPED","INSUFFICIENT_STOCK")
    def test_insufficient_stock_rejected_before_write(self):
        c=RecordingCursor();w=FulfillmentWrites(c,True)
        with self.assertRaisesRegex(RuntimeError,"stock"):
            w.shipment("A",1,[(1,3,4,5,"A")],{3:{4:[4,"A"]}})
        self.assertEqual(c.rows,[])
        self.assertEqual(w.allocations,[])
    def test_empty_flush_has_no_queries(self):
        c=RecordingCursor();w=FulfillmentWrites(c,True)
        w.flush()
        self.assertEqual(c.calls,[])
    def test_status_count_mismatch_fails(self):
        c=MagicMock();c.rowcount=0
        w=FulfillmentWrites(c,True);w.status(1,"SHIPPED")
        with self.assertRaisesRegex(RuntimeError,"Status write count"):
            w.flush()
    def test_allocation_count_mismatch_fails_before_movements(self):
        c=MagicMock();c.rowcount=0
        w=FulfillmentWrites(c,True)
        w.shipment("A",1,[(1,3,4,1,"A")],{3:{4:[2,"A"]}})
        with self.assertRaisesRegex(RuntimeError,"Allocation write count"):
            w.flush()
        c.executemany.assert_called_once()
    def test_movement_error_propagates(self):
        c=MagicMock();c.rowcount=1
        c.executemany.side_effect=[None,RuntimeError("db failure")]
        w=FulfillmentWrites(c,True)
        w.shipment("A",1,[(1,3,4,1,"A")],{3:{4:[2,"A"]}})
        with self.assertRaisesRegex(RuntimeError,"db failure"):
            w.flush()
        self.assertEqual(c.executemany.call_count,2)
        c.execute.assert_not_called()
