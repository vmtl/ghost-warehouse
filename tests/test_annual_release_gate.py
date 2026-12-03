import sys
import unittest
from pathlib import Path
from unittest.mock import patch
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"scripts"))
from annual_release_gate import validate_approval, require_approval, BRANCH, WINDOW, ENTITIES
from annual_replay import batch_result,DAYS,END

class AnnualReleaseGateTests(unittest.TestCase):
    def setUp(self):
        fingerprints={n:[30 if n=="daily_operations" else 100,"a"*32] for n in ENTITIES}
        self.record={"schema_version":2,"approved":True,"validation_type":"accelerated_only",
                     "implementation_sha256":"digest","dates":list(WINDOW),
                     "accelerated":{"branch_id":BRANCH,"run_ids":[123],"checks_passed":700,
                         "checks_failed":0,"day_seconds":{d:10 for d in WINDOW},
                         "fingerprints":fingerprints}}
    def test_verified_record(self):
        self.assertEqual(validate_approval(self.record,"digest"),self.record["accelerated"]["fingerprints"])
    def test_missing_approval_blocks_writes(self):
        with patch("annual_release_gate.APPROVAL") as path:
            path.is_file.return_value=False
            with self.assertRaisesRegex(RuntimeError,"approval artifact is missing"):
                require_approval("unused",DAYS[:30])
    def test_wrong_revision_rejected(self):
        with self.assertRaisesRegex(ValueError,"implementation"):
            validate_approval(self.record,"different")
    def test_incomplete_fingerprints_rejected(self):
        del self.record["accelerated"]["fingerprints"]["orders"]
        with self.assertRaisesRegex(ValueError,"fingerprints"):
            validate_approval(self.record,"digest")
    def test_incomplete_audit_rejected(self):
        self.record["accelerated"]["checks_passed"]=699
        with self.assertRaisesRegex(ValueError,"reconciliation"):
            validate_approval(self.record,"digest")
    def test_missing_timing_rejected(self):
        del self.record["accelerated"]["day_seconds"][WINDOW[0]]
        with self.assertRaisesRegex(ValueError,"timing"):
            validate_approval(self.record,"digest")
    def test_wrong_branch_rejected(self):
        self.record["accelerated"]["branch_id"]="production"
        with self.assertRaisesRegex(ValueError,"branch"):
            validate_approval(self.record,"digest")
    def test_duplicate_runs_rejected(self):
        self.record["accelerated"]["run_ids"]=[123,123]
        with self.assertRaisesRegex(ValueError,"duplicate"):
            validate_approval(self.record,"digest")
    def test_legacy_paired_approval_rejected(self):
        self.record["schema_version"]=1
        with self.assertRaisesRegex(ValueError,"not been approved"):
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
