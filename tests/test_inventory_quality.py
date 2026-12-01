import sys
import unittest
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from inventory_quality import assert_inventory_matches


class FakeCursor:
    def __init__(self, balances, movement=None):
        self.balances, self.movement = balances, movement
    def execute(self, query, params=None):
        self.query = query
        return self
    def fetchall(self):
        return self.balances
    def fetchone(self):
        return self.movement


class InventoryQualityTests(unittest.TestCase):
    def test_matching_balance(self):
        assert_inventory_matches(FakeCursor([(1, 2, 5)]), {(1, 2): 5})

    def test_variance_includes_movement_details(self):
        c = FakeCursor([(1, 2, 3)], (91, "SHIP", 2, "DAILY_SHIPMENT", "ORDER-1"))
        with self.assertRaisesRegex(RuntimeError, "expected=5, actual=3, variance=-2") as error:
            assert_inventory_matches(c, {(1, 2): 5})
        self.assertIn("latest movement id=91", str(error.exception))
        self.assertIn("ORDER-1", str(error.exception))

    def test_negative_inventory_fails_even_when_balances_match(self):
        with self.assertRaisesRegex(RuntimeError, "negative_stock=True"):
            assert_inventory_matches(FakeCursor([(1, 2, -1)]), {(1, 2): -1})

    def test_duplicate_balance_rows_fail(self):
        with self.assertRaisesRegex(RuntimeError, "Duplicate inventory balance"):
            assert_inventory_matches(FakeCursor([(1, 2, 5), (1, 2, 5)]), {(1, 2): 5})

    def test_missing_location_and_missing_movement(self):
        with self.assertRaisesRegex(RuntimeError, "no inventory movements found"):
            assert_inventory_matches(FakeCursor([]), {(1, 2): 4})


if __name__ == "__main__":
    unittest.main()
