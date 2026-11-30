import sys
import unittest
from datetime import date
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from replay_history import multiplier, operating_dates

class ReplayTests(unittest.TestCase):
    def test_pilot_calendar(self):
        days = list(operating_dates(date(2025,12,1), date(2025,12,30)))
        self.assertEqual(len(days), 26)
        self.assertTrue(all(d.weekday() != 6 for d in days))

    def test_seasonality(self):
        self.assertAlmostEqual(multiplier(date(2025,12,1)), 1.485)
        self.assertAlmostEqual(multiplier(date(2025,12,25)), 0.4725)

    def test_sunday(self):
        with self.assertRaises(ValueError):
            multiplier(date(2025,12,7))
