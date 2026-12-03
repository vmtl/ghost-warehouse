import sys
import unittest
from datetime import date
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"scripts"))
from annual_replay import DAYS,START,END,month_plan,remaining,secure_connection

class AnnualReplayTests(unittest.TestCase):
    def test_calendar(self):
        self.assertEqual(len(DAYS),313)
        self.assertEqual(DAYS[0],START)
        self.assertEqual(DAYS[-1],END)
        self.assertTrue(all(d.weekday()!=6 for d in DAYS))
    def test_months(self):
        p=month_plan()
        self.assertEqual(len(p),12)
        self.assertEqual(tuple(d for _,ds in p for d in ds),DAYS)
    def test_bounded_batch(self):
        self.assertEqual(remaining([],END,7),list(DAYS[:7]))
    def test_month_boundary(self):
        self.assertEqual(remaining(list(DAYS[:26]),END,7),[date(2025,12,31)])
    def test_resume(self):
        self.assertEqual(remaining(list(DAYS[:27]),END,7),list(DAYS[27:34]))
    def test_complete(self):
        self.assertEqual(remaining(list(DAYS),END,7),[])
    def test_gap_rejected(self):
        with self.assertRaises(ValueError):remaining([DAYS[1]],END,7)
    def test_old_target_rejected(self):
        with self.assertRaises(ValueError):remaining(list(DAYS[:2]),START,7)
    def test_invalid_batch_rejected(self):
        with self.assertRaises(ValueError):remaining([],END,0)
    def test_pinned_target_normalizes_connection(self):
        from psycopg.conninfo import conninfo_to_dict
        cfg=conninfo_to_dict(secure_connection("postgresql://historical_runner:fake@ep-rapid-shadow-besrhi21.c-9.us-east-2.aws.neon.tech/neondb"))
        self.assertEqual(cfg["host"],"ep-rapid-shadow-besrhi21.c-9.us-east-2.aws.neon.tech")
        self.assertEqual(cfg["sslmode"],"verify-full")
        self.assertEqual(cfg["channel_binding"],"require")
    def test_unprovisioned_target_rejected(self):
        with self.assertRaises(ValueError):secure_connection("postgresql://historical_runner:fake@ep-example.c-9.us-east-2.aws.neon.tech/neondb")
