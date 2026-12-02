import sys
import unittest
from datetime import date
from pathlib import Path
from unittest.mock import MagicMock
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from experiment_recovery import validate_dates, validate_checkpoint

D = date.fromisoformat

class ExperimentRecoveryTests(unittest.TestCase):
    def test_empty(self):
        self.assertIsNone(validate_dates([], "2025-12-30"))
    def test_contiguous_with_sunday_skipped(self):
        days = [D(f"2025-12-{i:02d}") for i in (1,2,3,4,5,6,8)]
        self.assertEqual(validate_dates(days, "2025-12-30"), D("2025-12-08"))
    def test_gap_rejected(self):
        with self.assertRaisesRegex(ValueError, "contiguous"):
            validate_dates([D("2025-12-01"),D("2025-12-03")], "2025-12-30")
    def test_duplicate_rejected(self):
        with self.assertRaises(ValueError):
            validate_dates([D("2025-12-01")]*2, "2025-12-30")
    def test_beyond_requested_end_rejected(self):
        with self.assertRaises(ValueError):
            validate_dates([D("2025-12-01"),D("2025-12-02")], "2025-12-01")
    def test_invalid_end_rejected(self):
        with self.assertRaises(ValueError):
            validate_dates([], "2025-12-31")
    def test_partial_checkpoint_audited(self):
        conn=MagicMock()
        day=D("2025-12-01")
        conn.execute.return_value.fetchall.side_effect=[[(day,)],[(day,"inventory","PASS")],[(day,"revenue","PASS")]]
        self.assertEqual(validate_checkpoint(conn,"2025-12-30"),day)
    def test_failed_reconciliation_rejected(self):
        conn=MagicMock()
        day=D("2025-12-01")
        conn.execute.return_value.fetchall.side_effect=[[(day,)],[(day,"inventory","FAIL")],[(day,"revenue","PASS")]]
        with self.assertRaisesRegex(ValueError,"Audit failed"):
            validate_checkpoint(conn,"2025-12-30")
    def test_missing_financial_history_rejected(self):
        conn=MagicMock()
        day=D("2025-12-01")
        conn.execute.return_value.fetchall.side_effect=[[(day,)],[(day,"inventory","PASS")],[]]
        with self.assertRaisesRegex(ValueError,"Financial audit"):
            validate_checkpoint(conn,"2025-12-30")
    def test_empty_history_with_orders_rejected(self):
        conn=MagicMock()
        conn.execute.return_value.fetchall.return_value=[]
        conn.execute.return_value.fetchone.return_value=(1,)
        with self.assertRaisesRegex(ValueError,"Unexpected records"):
            validate_checkpoint(conn,"2025-12-30")
