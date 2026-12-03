import sys
import unittest
from pathlib import Path
from unittest.mock import MagicMock
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"scripts"))
from simulate_day import insert_demand,insert_fulfillment_events

class BulkWriteTests(unittest.TestCase):
    demand=[("A",1,"WEB",None,[(3,2,10),(4,1,20)]),("B",2,"WEB",None,[(5,1,30)])]
    def test_order_returning_mapping_and_line_order(self):
        c=MagicMock()
        c.fetchone.side_effect=[("A",9),None,("B",15),None]
        c.nextset.side_effect=[True,None]
        insert_demand(c,self.demand,bulk=True)
        self.assertEqual(c.executemany.call_count,2)
        self.assertEqual(c.executemany.call_args_list[1].args[1],[(9,3,2,10,"A-01"),(9,4,1,20,"A-02"),(15,5,1,30,"B-01")])
    def test_wrong_returning_order_rejected(self):
        c=MagicMock()
        c.fetchone.return_value=("B",15)
        with self.assertRaisesRegex(RuntimeError,"RETURNING"):insert_demand(c,self.demand,bulk=True)
    def test_empty_demand(self):
        c=MagicMock()
        insert_demand(c,[],bulk=True)
        c.executemany.assert_not_called()
    def test_event_rows_equivalent(self):
        a,b=MagicMock(),MagicMock()
        for c,bulk in [(a,False),(b,True)]:
            insert_fulfillment_events(c,"A",9,1,2,3,4,"E1",bulk=bulk)
        self.assertEqual([x.args[1] for x in a.execute.call_args_list],b.executemany.call_args.args[1])
    def test_legacy_demand_equivalent(self):
        c=MagicMock()
        c.execute.return_value.fetchone.side_effect=[(9,),(15,)]
        insert_demand(c,self.demand)
        self.assertEqual([a.args[1] for a in c.execute.call_args_list if 'order_lines' in a.args[0]],[(9,3,2,10,"A-01"),(9,4,1,20,"A-02"),(15,5,1,30,"B-01")])
