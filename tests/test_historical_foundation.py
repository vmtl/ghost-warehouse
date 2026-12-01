import sys
import unittest
from datetime import date
from pathlib import Path
from zoneinfo import ZoneInfo

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from generate_daily_orders import generate
from load_initial_inventory import validate_capacity


class HistoricalFoundationTests(unittest.TestCase):
    def setUp(self):
        self.args = (date(2025, 12, 1), [(1, "ONLINE")],
                     [(1, 10), (2, 20)], ZoneInfo("America/Chicago"))

    def test_seed_reproducibility(self):
        self.assertEqual(generate(*self.args, scenario_seed=42),
                         generate(*self.args, scenario_seed=42))
        self.assertNotEqual(generate(*self.args, scenario_seed=42),
                            generate(*self.args, scenario_seed=43))

    def test_multiplier(self):
        base = generate(*self.args, scenario_seed=42)
        peak = generate(*self.args, scenario_seed=42, demand_multiplier=2)
        self.assertEqual(len(peak), 2 * len(base))

    def test_invalid_multiplier(self):
        for value in (0, -1, 6):
            with self.subTest(value=value), self.assertRaises(ValueError):
                generate(*self.args, demand_multiplier=value)

    def test_default_determinism(self):
        self.assertEqual(generate(*self.args), generate(*self.args))
        self.assertTrue(150 <= len(generate(*self.args)) <= 400)

    def test_capacity_boundary(self):
        validate_capacity(5, 5, 10, 2, (1, 2, 3), (1, 2, 3))

    def test_total_weight_rejected(self):
        with self.assertRaises(ValueError):
            validate_capacity(5, 10, 9, 2, (1, 2, 3), (1, 2, 3))

    def test_invalid_quantity_and_dimensions(self):
        for qty, dims in [(0, (1, 2, 3)), (11, (1, 2, 3)), (1, (2, 2, 3))]:
            with self.subTest(qty=qty, dims=dims), self.assertRaises(ValueError):
                validate_capacity(qty, 10, 100, 2, dims, (1, 2, 3))


if __name__ == "__main__":
    unittest.main()
