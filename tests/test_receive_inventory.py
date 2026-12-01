import unittest
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from receive_inventory import capacity, build_plan


class ReceivingTests(unittest.TestCase):
    def test_cumulative_limits(self):
        self.assertEqual(capacity((2, 10, 10, 10), (40, 5, 20, 20, 20, '0.008')), 2)
        self.assertEqual(capacity((1, 30, 10, 10), (40, 50, 20, 20, 20, '0.008')), 0)
        self.assertEqual(capacity((1, 10, 10, 10), (40, 50, 20, 20, 20, '0.003')), 3)

    def test_no_mixing_and_overflow(self):
        slots = [(1,'A',2,10,20,10,10,'0.002',1), (2,'B',2,10,20,10,10,'0.002',1), (3,'C',2,10,20,10,10,'0.002',1)]
        lines = [(11,1,1,4,1,10,10,10),(12,1,2,2,1,10,10,10)]
        placements, deferred = build_plan(lines,slots,[(1,1,1),(9,3,1)])
        self.assertEqual(placements,[(11,1,1,1,1),(11,1,1,2,2)])
        self.assertEqual(deferred,3)

    def test_existing_overcapacity_not_expanded(self):
        slots = [(1,'A',40,10,20,10,10,'0.002',1)]
        self.assertEqual(build_plan([(1,1,1,2,1,10,10,10)],slots,[(1,1,5)]),([],2))

    def test_rotation_opt_in(self):
        product = (1, 30, 10, 10)
        slot = (40, 50, 20, 30, 10, '0.006')
        self.assertEqual(capacity(product, slot), 0)
        self.assertEqual(capacity(product, slot, allow_rotation=True), 2)

    def test_rotation_preserves_inventory_limits(self):
        product = (2, 30, 10, 10)
        slot = (40, 5, 20, 30, 10, '0.006')
        self.assertEqual(capacity(product, slot, allow_rotation=True), 2)

    def test_rotation_receiving_demand_and_sku_segregation(self):
        slots = [(1, 'A', 40, 50, 20, 30, 10, '0.006', 1),
                 (2, 'B', 40, 50, 20, 30, 10, '0.006', 2)]
        lines = [(11, 1, 1, 2, 1, 30, 10, 10),
                 (12, 1, 2, 2, 1, 30, 10, 10)]
        self.assertEqual(build_plan(lines, slots, []), ([], 4))
        placements, deferred = build_plan(lines, slots, [], allow_rotation=True)
        self.assertEqual(placements, [(11, 1, 1, 1, 2), (12, 1, 2, 2, 2)])
        self.assertEqual(deferred, 0)

    def test_empty(self):
        self.assertEqual(build_plan([],[],[]),([],0))


if __name__ == '__main__':
    unittest.main()
