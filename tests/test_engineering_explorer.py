import json
import sqlite3
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

class EngineeringExplorerTests(unittest.TestCase):
    def setUp(self):
        self.evidence = json.loads((ROOT / "app/data-engineering/engineering-evidence.json").read_text())
        self.schema = json.loads((ROOT / "app/data-engineering/schema-evidence.json").read_text())
        self.snapshot = json.loads((ROOT / "app/portfolio/experiment-snapshot.json").read_text())

    def test_archived_sql_results(self):
        with sqlite3.connect(":memory:") as db:
            db.row_factory = sqlite3.Row
            db.execute("CREATE TABLE archived_daily (scenario TEXT, operating_date TEXT, orders INTEGER, shipped INTEGER, PRIMARY KEY(scenario,operating_date))")
            for scenario in ("control","optimized"):
                db.executemany("INSERT INTO archived_daily VALUES (?,?,?,?)", [(scenario,r["date"],r["orders"],r["shipped"]) for r in self.snapshot["receiving"][scenario]])
            actual = [dict(row) for row in db.execute(self.evidence["query"])]
        self.assertEqual(actual,self.evidence["results"])
        self.assertEqual([r["shipped_orders"] for r in actual],[4983,5681])

    def test_catalog_consistency(self):
        tables = self.schema
        names = {t["name"] for t in tables}
        self.assertEqual(len(names),len(tables))
        self.assertEqual(len(tables),41)
        self.assertEqual(len([n for n in names if n.startswith("analytics.dim_")]),6)
        for t in tables:
            self.assertIn(t["name"],t["ddl"])
            for link in t["links"]:
                self.assertIn(link["target"],t["ddl"])
                self.assertIn(link["target"],names)

    def test_quality_lineage_and_performance_scope(self):
        rules = self.evidence["quality"]
        self.assertEqual(len({r["id"] for r in rules}),26)
        self.assertEqual(len(self.evidence["lineage"]),10)
        self.assertEqual(len(self.evidence["examples"]),6)
        self.assertTrue(all(e["code"] for e in self.evidence["examples"]))
        self.assertEqual(self.evidence["performance"]["checks"],700)
        self.assertIn("Single-arm",self.evidence["performance"]["limitation"])
