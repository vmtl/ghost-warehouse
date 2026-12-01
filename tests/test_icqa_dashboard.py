"""Static regression checks for the ICQA dashboard's honest empty-data state."""
import unittest
from pathlib import Path

PAGE = (Path(__file__).resolve().parents[1] / "web" / "icqa" / "index.html")


class TestICQADashboard(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.html = PAGE.read_text(encoding="utf-8")

    def test_missing_accuracy_has_explicit_label(self):
        self.assertIn("value==null?'No accuracy data'", self.html)
        self.assertIn("accuracyLabel(s.inventory_count_accuracy_pct)", self.html)

    def test_daily_rows_use_same_null_handling(self):
        self.assertIn("count_accuracy_pct:accuracyLabel(d.count_accuracy_pct)", self.html)

    def test_no_false_success_message_for_unobserved_counts(self):
        self.assertIn("No completed physical counts; accuracy is not yet available.", self.html)

    def test_navigation_targets_exist(self):
        for section in ("overview", "trends", "investigations-section", "definitions"):
            self.assertIn(f'href="#{section}"', self.html)
            self.assertIn(f'id="{section}"', self.html)


if __name__ == "__main__":
    unittest.main()
