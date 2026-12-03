import sys
import unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"scripts"))
from annual_replay import DAYS, OPERATIONAL_CHECKS, GLOBAL_CHECKS, FINANCIAL_CHECKS, validate_coverage

class AnnualAuditCoverageTests(unittest.TestCase):
    def setUp(self):
        self.dates=DAYS[:2]
        self.ops=[(d,n,"PASS") for d in self.dates for n in sorted(OPERATIONAL_CHECKS)]
        self.ops += [(None,n,"PASS") for n in sorted(GLOBAL_CHECKS)]
        self.fin=[(d,n,"PASS") for d in self.dates for n in sorted(FINANCIAL_CHECKS)]
    def test_exact_rule_coverage(self):
        self.assertEqual(validate_coverage(self.ops,self.fin,self.dates),2)
        self.assertEqual((len(self.ops),len(self.fin)),(36,20))
    def test_duplicate_replacing_missing_rule_rejected(self):
        with self.assertRaisesRegex(ValueError,"coverage"):
            validate_coverage(self.ops[:-1]+self.ops[:1],self.fin,self.dates)
    def test_wrong_rule_same_count_rejected(self):
        d,n,s=self.fin[0]
        with self.assertRaisesRegex(ValueError,"coverage"):
            validate_coverage(self.ops,[(d,"unknown",s)]+self.fin[1:],self.dates)
    def test_failed_rule_rejected(self):
        d,n,s=self.ops[0]
        with self.assertRaisesRegex(ValueError,"Audit failed"):
            validate_coverage([(d,n,"FAIL")]+self.ops[1:],self.fin,self.dates)
    def test_missing_global_or_financial_day_rejected(self):
        for ops,fin in ((self.ops[:-1],self.fin),(self.ops,self.fin[:10])):
            with self.assertRaisesRegex(ValueError,"coverage"):
                validate_coverage(ops,fin,self.dates)
