import sys
import unittest
from pathlib import Path
from datetime import datetime, timezone
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from icqa_investigations import submit_count, resolve_investigation


class FakeCursor:
    def __init__(self, expected=10, status="PLANNED"):
        self.expected, self.status, self.updates = expected, status, []
        self.selected = None
    def execute(self, sql, params):
        if sql.lstrip().startswith("SELECT system_quantity, status"):
            self.selected = (self.expected, self.status)
        elif sql.lstrip().startswith("SELECT status"):
            self.selected = (self.status,)
        elif sql.lstrip().startswith("UPDATE"):
            self.updates.append((sql, params))
        return self
    def fetchone(self):
        return self.selected


class InvestigationTests(unittest.TestCase):
    def setUp(self):
        self.now = datetime(2025, 12, 1, tzinfo=timezone.utc)

    def test_matching_count_passes(self):
        cursor = FakeCursor()
        result = submit_count(cursor, 1, 10, self.now)
        self.assertEqual(result["status"], "PASS")
        self.assertEqual(result["variance"], 0)

    def test_shortage_opens_investigation(self):
        result = submit_count(FakeCursor(), 1, 8, self.now)
        self.assertEqual((result["status"], result["variance"]), ("INVESTIGATE", -2))

    def test_overage_opens_investigation(self):
        self.assertEqual(submit_count(FakeCursor(), 1, 12, self.now)["variance"], 2)

    def test_negative_count_rejected(self):
        with self.assertRaises(ValueError):
            submit_count(FakeCursor(), 1, -1, self.now)

    def test_cannot_overwrite_completed_count(self):
        for status in ("PASS", "INVESTIGATE", "RESOLVED"):
            with self.subTest(status=status):
                cursor = FakeCursor(status=status)
                with self.assertRaisesRegex(ValueError, f"already {status}"):
                    submit_count(cursor, 1, 10, self.now)
                self.assertEqual(cursor.updates, [])

    def test_resolution_requires_cause_and_action(self):
        with self.assertRaisesRegex(ValueError, "Root cause"):
            resolve_investigation(FakeCursor(status="INVESTIGATE"), 1, "", "reviewed", self.now)
        with self.assertRaisesRegex(ValueError, "Resolution"):
            resolve_investigation(FakeCursor(status="INVESTIGATE"), 1, "mis-pick", "", self.now)

    def test_resolution_only_for_open_investigation(self):
        with self.assertRaisesRegex(ValueError, "Cannot resolve"):
            resolve_investigation(FakeCursor(status="PASS"), 1, "mis-pick", "documented", self.now)

    def test_resolution_records_no_inventory_adjustment(self):
        cursor = FakeCursor(status="INVESTIGATE")
        result = resolve_investigation(cursor, 1, "mis-pick", "recounted and documented", self.now)
        self.assertEqual(result["status"], "RESOLVED")
        self.assertEqual(len(cursor.updates), 1)
        self.assertIn("ghost.icqa_cycle_counts", cursor.updates[0][0])
        self.assertNotIn("inventory_movements", cursor.updates[0][0])


if __name__ == "__main__":
    unittest.main()
