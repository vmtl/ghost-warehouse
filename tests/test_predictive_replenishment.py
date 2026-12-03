import sys
import unittest
from datetime import date
from decimal import Decimal
from pathlib import Path
from unittest.mock import MagicMock
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"scripts"))
from replenishment import predictive_reorder_point,predictive_plan,read_demand_history,plan

class PredictiveReplenishmentTests(unittest.TestCase):
    def test_constant_demand_sunday_adjustment(self):
        self.assertEqual(predictive_reorder_point(date(2025,12,30),5,[2]*14),10)
    def test_zero_demand(self):
        self.assertEqual(predictive_reorder_point(date(2025,12,30),5,[0]*14),0)
    def test_invalid_history(self):
        for history in ([1]*13,[-1]*14):
            with self.assertRaises(ValueError):
                predictive_reorder_point(date(2025,12,30),5,history)
    def test_inventory_position_includes_backlog_and_inbound(self):
        row=(1,'SKU',1,'SUP',5,Decimal(0),Decimal(10),4,3,5,7)
        result=predictive_plan([row],{1:[2]*14},date(2025,12,30))
        self.assertEqual(result[0][1],[(1,'SKU',9,Decimal(10))])
        self.assertEqual(result[0][2],Decimal(90))
        self.assertEqual(plan([row])[0][1][0][2],7)
    def test_sufficient_position(self):
        row=(1,'SKU',1,'SUP',5,Decimal(0),Decimal(10),4,20,0,0)
        self.assertEqual(predictive_plan([row],{1:[2]*14},date(2025,12,30)),[])
    def test_variability_adds_safety_stock(self):
        self.assertGreater(predictive_reorder_point(date(2025,12,30),5,[0,4]*7),10)
    def test_missing_dates_fail_closed(self):
        c=MagicMock();c.execute.return_value=[]
        with self.assertRaises(RuntimeError):read_demand_history(c,date(2025,12,30),[1])
