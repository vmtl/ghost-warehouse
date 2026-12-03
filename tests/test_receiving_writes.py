import sys
import unittest
from datetime import date
from pathlib import Path
from unittest.mock import MagicMock,patch
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"scripts"))
import receive_inventory as r

class ReceivingWritesTests(unittest.TestCase):
    day=date(2025,12,31)
    placements=[(11,1,5,20,2),(11,1,5,21,3),(12,2,6,30,4)]
    codes=["RCV-20251231-11-20","RCV-20251231-11-21","RCV-20251231-12-30"]
    def test_returning_mapping_and_exact_receipt_rows(self):
        legacy=MagicMock()
        legacy.execute.return_value.fetchone.side_effect=[(8,),(19,),(22,)]
        self.assertEqual(r.persist_receipts(legacy,self.day,123,self.placements),9)
        bulk=MagicMock()
        bulk.fetchone.side_effect=[(self.codes[0],8),None,(self.codes[1],19),None,(self.codes[2],22),None]
        bulk.nextset.side_effect=[True,True,None]
        bulk.rowcount=3
        self.assertEqual(r.persist_receipts(bulk,self.day,123,self.placements,bulk=True),9)
        self.assertEqual(bulk.executemany.call_args_list[0].args[1],
            [x.args[1] for x in legacy.execute.call_args_list if x.args[0]==r.RECEIPT_MOVEMENT_SQL])
        self.assertEqual(bulk.executemany.call_args_list[1].args[1],
            [x.args[1] for x in legacy.execute.call_args_list if x.args[0]==r.RECEIPT_SQL])
    def test_returning_mismatch_rejected(self):
        c=MagicMock();c.fetchone.return_value=("unexpected",2)
        with self.assertRaisesRegex(RuntimeError,"RETURNING"):
            r.persist_receipts(c,self.day,123,self.placements,bulk=True)
        self.assertEqual(c.executemany.call_count,1)
    def test_chunk_boundary(self):
        c=MagicMock()
        c.fetchone.side_effect=[(self.codes[0],8),None,(self.codes[1],19),None,(self.codes[2],22),None]
        c.nextset.side_effect=[True,None,None]
        def execute_many(sql,rows,**kwargs):
            c.rowcount=len(rows)
        c.executemany.side_effect=execute_many
        with patch.object(r,"RECEIVING_CHUNK",2):
            self.assertEqual(r.persist_receipts(c,self.day,123,self.placements,bulk=True),9)
        self.assertEqual(c.executemany.call_count,4)
    def test_receipt_count_mismatch_rejected(self):
        c=MagicMock();c.fetchone.side_effect=[(self.codes[0],8),None];c.nextset.return_value=None;c.rowcount=0
        with self.assertRaisesRegex(RuntimeError,"Receipt write count"):
            r.persist_receipts(c,self.day,123,self.placements[:1],bulk=True)
    def test_grouped_purchase_status_matches_original(self):
        lines=[(11,1),(12,2),(13,3),(14,3),(15,4)]
        totals=[(1,0,5),(2,4,3),(3,5,0),(4,0,10)]
        old=MagicMock();old.execute.return_value.fetchone.side_effect=[v[1:] for v in totals]
        r.update_purchase_statuses(old,lines)
        c=MagicMock()
        c.execute.return_value.fetchall.return_value=totals
        def execute(sql,args):
            if sql.startswith("UPDATE"):c.rowcount=len(args[1])
            return c
        c.execute.side_effect=execute
        c.fetchall.return_value=totals
        r.update_purchase_statuses(c,lines,bulk=True)
        expected=[x.args[1] for x in old.execute.call_args_list if x.args[0]==r.PO_STATUS_SQL]
        actual=[(status,po) for x in c.execute.call_args_list if x.args[0].startswith("UPDATE")
                for status,ids in [x.args[1]] for po in ids]
        self.assertCountEqual(expected,actual)
        self.assertEqual(c.execute.call_count,4)
    def test_missing_purchase_aggregation_rejected(self):
        c=MagicMock();c.execute.return_value.fetchall.return_value=[(1,0,5)]
        with self.assertRaisesRegex(RuntimeError,"coverage"):
            r.update_purchase_statuses(c,[(11,1),(12,2)],bulk=True)
        self.assertEqual(c.execute.call_count,1)
    def test_empty_inputs_do_not_query(self):
        c=MagicMock()
        self.assertEqual(r.persist_receipts(c,self.day,123,[],bulk=True),0)
        r.update_purchase_statuses(c,[],bulk=True)
        c.execute.assert_not_called();c.executemany.assert_not_called()
