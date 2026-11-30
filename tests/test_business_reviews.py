import sys
import unittest
from pathlib import Path
from decimal import Decimal
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'scripts'))
from business_reviews import render

class BusinessReviewTests(unittest.TestCase):
    def test_empty(self):
        self.assertEqual(render([]).count('No completed operating days.'),3)

    def test_exceptions_and_comparison(self):
        r=dict(grain='day',period_start='2026-11-24',first_operating_day='2026-11-24',last_operating_day='2026-11-24',operating_days=1,new_orders=10,shipped_orders=5,shipped_units=5,units_received=0,opening_inventory=100,closing_inventory=95,opening_backlog=0,closing_backlog=5,net_backlog_growth=5,purchase_value=Decimal('12.34'),shipment_to_demand_pct=Decimal('50'))
        later=dict(r,period_start='2026-11-25',new_orders=12,closing_backlog=8,shipment_to_demand_pct=None)
        result=render([r,later])
        self.assertIn('demand exceeded shipments',result)
        self.assertIn('does not reconcile',result)
        self.assertIn('New Orders per operating day change: +2.00',result)
        self.assertIn('$12.34',result)
        self.assertIn('N/A',result)
