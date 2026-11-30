import sys
import unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'scripts'))
from reconcile_pipeline import records

class RecoveryTests(unittest.TestCase):
    def test_outcomes_and_attempts(self):
        job=dict(name='daily-operations',status='completed',completed_at='2026-11-30T07:01:00Z',steps=[
            dict(name='Run automated tests',conclusion='success',started_at='2026-11-30T07:00:00Z',completed_at='2026-11-30T07:00:05Z'),
            dict(name='Execute warehouse operations',conclusion='cancelled',started_at='2026-11-30T07:00:05Z',completed_at='2026-11-30T07:01:00Z'),
            dict(name='Generate business reviews',conclusion='skipped'),
            dict(name='Publish business review artifact',conclusion='failure')])
        rows=list(records({'id':123},2,[job]))
        self.assertEqual(len(rows),4)
        self.assertTrue(all(r[1]==2 for r in rows))
        self.assertEqual([(r[5],r[6]) for r in rows],[('SUCCESS',True),('CANCELLED',True),('SKIPPED',False),('FAILURE',False)])

    def test_unfinished_job(self):
        self.assertEqual(list(records({'id':123},1,[dict(name='daily-operations',status='in_progress')])),[])

    def test_database_unavailable(self):
        from unittest.mock import patch
        import reconcile_pipeline
        import psycopg
        with patch.dict('os.environ',{'DATABASE_URL':'unused'}), patch('psycopg.connect',side_effect=psycopg.OperationalError('unavailable')), patch.object(reconcile_pipeline,'pages') as pages:
            with self.assertRaises(psycopg.OperationalError):
                reconcile_pipeline.main()
            pages.assert_not_called()

    def test_api_failure_rolls_back(self):
        from unittest.mock import patch, MagicMock
        import reconcile_pipeline
        conn=MagicMock()
        context=MagicMock()
        context.__enter__.return_value=conn
        with patch.dict('os.environ',{'DATABASE_URL':'unused'}), patch('psycopg.connect',return_value=context), patch.object(reconcile_pipeline,'pages',side_effect=OSError('API unavailable')):
            with self.assertRaises(OSError):
                reconcile_pipeline.main()
        self.assertIs(context.__exit__.call_args.args[0],OSError)
