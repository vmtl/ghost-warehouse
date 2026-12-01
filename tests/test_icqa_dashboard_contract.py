"""Regression checks for the lightweight ICQA dashboard's no-data behavior."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
PAGE = ROOT / "web" / "icqa" / "index.html"
SQL = ROOT / "sql" / "012_icqa_dashboard.sql"


class ICQADashboardContractTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.page = PAGE.read_text(encoding="utf-8")
        cls.sql = SQL.read_text(encoding="utf-8")

    def test_unobserved_accuracy_is_not_zero_or_perfect(self):
        self.assertIn("value==null?'No accuracy data'", self.page)
        self.assertIn("accuracyLabel(s.inventory_count_accuracy_pct)", self.page)
        self.assertIn("accuracyLabel(d.count_accuracy_pct)", self.page)
        self.assertIn("nullif(count(*) FILTER (WHERE counted_quantity IS NOT NULL),0)", self.sql)

    def test_no_fabricated_results_on_failed_api_request(self):
        self.assertIn("if(!response.ok)throw new Error", self.page)
        self.assertIn("No metrics have been assumed.", self.page)

    def test_dashboard_is_read_only(self):
        self.assertIn("fetch('/api/icqa',{cache:'no-store'})", self.page)
        self.assertNotIn("method:'POST'", self.page)
        self.assertNotIn("method:'DELETE'", self.page)

    def test_discrepancies_show_shortage_and_overage_labels(self):
        self.assertIn("'Shortage ('", self.page)
        self.assertIn("'Overage (+'", self.page)
        self.assertIn('varianceLabel(i.variance)', self.page)
        self.assertIn('Discrepancy type', self.page)

    def test_discrepancy_resolution_does_not_inflate_accuracy(self):
        self.assertIn("WHERE counted_quantity = system_quantity", self.sql)
        self.assertNotIn("WHERE status IN ('PASS','RESOLVED')", self.sql)


if __name__ == "__main__":
    unittest.main()
