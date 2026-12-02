import sys
import unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"scripts"))
from compare_replays import compare,ENTITIES

class ReplayComparisonTests(unittest.TestCase):
    def rows(self):
        return [(name,0 if name=="inbound_receipts" else 1,"a"*32) for name in sorted(ENTITIES)]
    def test_equivalent_rows(self):
        a=self.rows()
        self.assertTrue(all(r[-1] for r in compare(a,list(reversed(a)))))
    def test_changed_payload(self):
        a=self.rows(); b=[(n,c,"b"*32 if n=="orders" else d) for n,c,d in a]
        self.assertFalse(next(r[-1] for r in compare(a,b) if r[0]=="orders"))
    def test_changed_count(self):
        a=self.rows(); b=[(n,c+1 if n=="orders" else c,d) for n,c,d in a]
        self.assertFalse(next(r[-1] for r in compare(a,b) if r[0]=="orders"))
    def test_missing_entity(self):
        with self.assertRaises(ValueError):compare(self.rows(),self.rows()[1:])
    def test_duplicate_entity(self):
        a=self.rows()
        with self.assertRaises(ValueError):compare(a,a+[a[0]])
    def test_empty_replay_rejected(self):
        a=[(n,0,d) for n,c,d in self.rows()]
        with self.assertRaises(ValueError):compare(a,a)
