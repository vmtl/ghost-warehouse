import sys
import unittest
from pathlib import Path
from unittest.mock import MagicMock
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"scripts"))
from simulate_day import load_pending_lines

class BatchOrderLineTests(unittest.TestCase):
    def test_groups_rows_and_preserves_line_order(self):
        c=MagicMock()
        c.execute.return_value=[(1,10,100,2),(1,11,101,1),(2,12,102,3)]
        result=load_pending_lines(c,[(2,"B",None),(1,"A",None)])
        self.assertEqual(result,{1:[(10,100,2),(11,101,1)],2:[(12,102,3)]})
        c.execute.assert_called_once()
        self.assertEqual(c.execute.call_args.args[1],([2,1],))
        self.assertIn("ORDER BY order_id,order_line_id",c.execute.call_args.args[0])
    def test_no_pending_orders(self):
        c=MagicMock()
        self.assertEqual(load_pending_lines(c,[]),{})
        c.execute.assert_not_called()
    def test_missing_lines_not_fabricated(self):
        c=MagicMock()
        c.execute.return_value=[]
        self.assertEqual(load_pending_lines(c,[(1,"A",None)]).get(1,[]),[])
