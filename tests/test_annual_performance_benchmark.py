import sys
import unittest
from datetime import date
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"scripts"))
from annual_performance_benchmark import DAYS, WINDOW, remaining, connection, FINGERPRINTS

class AnnualPerformanceBenchmarkTests(unittest.TestCase):
    def test_fixed_window(self):
        self.assertEqual(WINDOW,tuple(date.fromisoformat(d) for d in
            ("2025-12-31","2026-01-01","2026-01-02","2026-01-03")))
        self.assertEqual(remaining(DAYS[:26]),WINDOW)
        self.assertEqual(remaining(DAYS[:29]),WINDOW[-1:])
        self.assertEqual(remaining(DAYS[:30]),())
    def test_invalid_checkpoint_rejected(self):
        for dates in (DAYS[:25],DAYS[:31],DAYS[:26]+DAYS[27:29]):
            with self.assertRaises(ValueError):
                remaining(dates)
    def test_mode_isolation(self):
        url="postgresql://historical_runner:fake@ep-rapid-shadow-besrhi21.c-9.us-east-2.aws.neon.tech/neondb"
        self.assertIn("verify-full",connection("accelerated",url))
        with self.assertRaises(ValueError):
            connection("baseline",url)
        with self.assertRaises(ValueError):
            connection("accelerated",url.replace("ep-rapid-shadow-besrhi21","ep-morning-band-beew1bwq"))
    def test_pooled_endpoint_rejected(self):
        with self.assertRaises(ValueError):
            connection("accelerated","postgresql://historical_runner:fake@ep-rapid-shadow-besrhi21-pooler.c-9.us-east-2.aws.neon.tech/neondb")
    def test_opening_fingerprint_coverage(self):
        self.assertEqual(len(FINGERPRINTS),12)
        self.assertTrue(all(n>0 and len(h)==32 for n,h in FINGERPRINTS.values()))
