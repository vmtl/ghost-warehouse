import copy
import sys
import unittest
from pathlib import Path
from unittest.mock import patch
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"scripts"))
from annual_release_gate import validate_approval, require_approval, BRANCHES, WINDOW, ENTITIES
from annual_replay import batch_result,DAYS,END

class AnnualReleaseGateTests(unittest.TestCase):
    def setUp(self):
        fingerprints={n:[30 if n=="daily_operations" else 100,"a"*32] for n in ENTITIES}
        self.record={"schema_version":1,"approved":True,"implementation_sha256":"digest",
                     "dates":list(WINDOW),"arms":{}}
        for i,(mode,branch) in enumerate(BRANCHES.items(),1):
            self.record["arms"][mode]={"branch_id":branch,"run_id":i,"checks_passed":700,
                "checks_failed":0,"day_seconds":{d:10/i for d in WINDOW},
                "fingerprints":copy.deepcopy(fingerprints)}
    def test_verified_record(self):
        self.assertEqual(validate_approval(self.record,"digest"),self.record["arms"]["accelerated"]["fingerprints"])
    def test_missing_approval_blocks_writes(self):
        with patch("annual_release_gate.APPROVAL") as path:
            path.is_file.return_value=False
            with self.assertRaisesRegex(RuntimeError,"approval artifact is missing"):
                require_approval("unused",DAYS[:30])
    def test_wrong_revision_rejected(self):
        with self.assertRaisesRegex(ValueError,"implementation"):
            validate_approval(self.record,"different")
    def test_fingerprint_mismatch_rejected(self):
        self.record["arms"]["accelerated"]["fingerprints"]["orders"][1]="b"*32
        with self.assertRaisesRegex(ValueError,"fingerprints differ"):
            validate_approval(self.record,"digest")
    def test_incomplete_audit_rejected(self):
        self.record["arms"]["baseline"]["checks_passed"]=699
        with self.assertRaisesRegex(ValueError,"reconciliation"):
            validate_approval(self.record,"digest")
    def test_no_speedup_rejected(self):
        self.record["arms"]["accelerated"]["day_seconds"]={d:10 for d in WINDOW}
        with self.assertRaisesRegex(ValueError,"runtime improvement"):
            validate_approval(self.record,"digest")
    def test_wrong_branch_rejected(self):
        self.record["arms"]["accelerated"]["branch_id"]="production"
        with self.assertRaisesRegex(ValueError,"branch"):
            validate_approval(self.record,"digest")
    def test_duplicate_runs_rejected(self):
        self.record["arms"]["accelerated"]["run_id"]=1
        with self.assertRaisesRegex(ValueError,"distinct"):
            validate_approval(self.record,"digest")

class AnnualContinuationTests(unittest.TestCase):
    def test_partial_progress_continues(self):
        result=batch_result(DAYS[:30],DAYS[:35],END)
        self.assertEqual((result["complete"],result["committed"],result["remaining"]),(False,5,278))
    def test_complete_stops(self):
        self.assertEqual(batch_result(DAYS[:-1],DAYS,END)["complete"],True)
        self.assertEqual(batch_result(DAYS,DAYS,END)["committed"],0)
    def test_no_progress_stops(self):
        with self.assertRaisesRegex(RuntimeError,"no progress"):
            batch_result(DAYS[:30],DAYS[:30],END)
    def test_gaps_and_overshoot_rejected(self):
        with self.assertRaises(ValueError):
            batch_result(DAYS[:30],DAYS[:30]+DAYS[31:32],END)
        with self.assertRaises(ValueError):
            batch_result(DAYS[:30],DAYS[:32],DAYS[30])
