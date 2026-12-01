import sys
import unittest
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from cycle_counts import select_cycle_counts, evaluate_cycle_count


class CycleCountTests(unittest.TestCase):
    def test_deterministic_and_unique(self):
        balances = [(1, 10, 4), (2, 11, 7), (3, 12, 0), (4, 13, 8)]
        first = select_cycle_counts(balances, "2025-12-01", 3)
        self.assertEqual(first, select_cycle_counts(list(reversed(balances)), "2025-12-01", 3))
        self.assertEqual(len(first), 3)
        self.assertEqual(len({(p, l) for p, l, _ in first}), 3)

    def test_sample_size_and_invalid_balances(self):
        self.assertEqual(select_cycle_counts([(1, 1, 5)], "2025-12-01", 4), [(1, 1, 5)])
        with self.assertRaisesRegex(ValueError, "Duplicate balance"):
            select_cycle_counts([(1, 1, 5), (1, 1, 5)], "2025-12-01")
        with self.assertRaisesRegex(ValueError, "Negative balance"):
            select_cycle_counts([(1, 1, -1)], "2025-12-01")
        with self.assertRaisesRegex(ValueError, "sample_size"):
            select_cycle_counts([], "2025-12-01", -1)

    def test_exact_match_passes(self):
        result = evaluate_cycle_count(1, 2, 9, 9)
        self.assertEqual((result["variance"], result["status"]), (0, "PASS"))

    def test_shortage_and_overage_require_investigation(self):
        self.assertEqual(evaluate_cycle_count(1, 2, 9, 7)["variance"], -2)
        self.assertEqual(evaluate_cycle_count(1, 2, 9, 11)["variance"], 2)
        self.assertEqual(evaluate_cycle_count(1, 2, 9, 11)["status"], "INVESTIGATE")

    def test_negative_count_is_rejected(self):
        with self.assertRaises(ValueError):
            evaluate_cycle_count(1, 2, 0, -1)


if __name__ == "__main__":
    unittest.main()
