import sys
import unittest
from datetime import date
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from audit_history import validate

DAY = date(2025, 12, 1)

class AuditTests(unittest.TestCase):
    def test_pass(self):
        self.assertEqual(validate([(DAY, "inventory", "PASS")], {DAY}), 1)
    def test_failed_check(self):
        with self.assertRaises(ValueError):
            validate([(DAY, "inventory", "FAIL")], {DAY})
    def test_empty_history(self):
        with self.assertRaises(ValueError):
            validate([(None, "historical_days_present", "NOT_RUN")], {DAY})
    def test_missing_date(self):
        with self.assertRaises(ValueError):
            validate([(DAY, "inventory", "PASS")], {DAY, date(2025,12,2)})
    def test_unexpected_date(self):
        with self.assertRaises(ValueError):
            validate([(DAY, "inventory", "PASS")], set())
    def test_empty_results(self):
        with self.assertRaises(ValueError):
            validate([], set())
