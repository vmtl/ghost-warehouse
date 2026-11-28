import sys
import unittest
from datetime import date, datetime, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'scripts'))
from run_daily import missing_days, completed_yesterday


def d(value):
    return date.fromisoformat(value)


class CatchUpTests(unittest.TestCase):
    def setUp(self):
        self.history = [d(f'2026-11-{day}') for day in range(24, 29)]

    def test_skips_sunday_and_preserves_order(self):
        self.assertEqual(missing_days(self.history, d('2026-12-02')),
                         [d('2026-11-30'), d('2026-12-01'), d('2026-12-02')])

    def test_already_current_or_ahead(self):
        for cutoff in ('2026-11-27', '2026-11-28', '2026-11-29'):
            self.assertEqual(missing_days(self.history, d(cutoff)), [])

    def test_rejects_gapped_or_empty_history(self):
        for history in ([], self.history[:2] + self.history[3:]):
            with self.assertRaises(RuntimeError):
                missing_days(history, d('2026-12-01'))

    def test_local_cutoff(self):
        now = datetime(2026, 11, 30, 2, tzinfo=timezone.utc)
        self.assertEqual(completed_yesterday(now), d('2026-11-28'))


if __name__ == '__main__':
    unittest.main()
