import os
import sys
import unittest
from datetime import date
from pathlib import Path
from unittest.mock import MagicMock, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import replay_history as replay
import simulate_day as simulation

DAY = date(2025, 12, 1)
URL = "postgresql://historical.invalid/test"

class RecoveryTests(unittest.TestCase):
    def invoke(self, connection, runner, end="2025-12-02", seed=20251201, default="postgresql://production.invalid/test"):
        with patch.dict(os.environ, {"HISTORICAL_DATABASE_URL": URL, "DATABASE_URL": default}, clear=True), patch.object(sys, "argv", ["replay", "--start", str(DAY), "--end", end, "--seed", str(seed)]), patch.object(replay.psycopg, "connect", connection), patch.object(replay, "run", runner):
            replay.main()

    def connection(self, scenario=(DAY, 20251201, "seasonal-v1"), pilot=None):
        connect = MagicMock()
        conn = connect.return_value.__enter__.return_value
        conn.execute.return_value.fetchone.side_effect = [pilot, scenario]
        return connect

    def test_equal_urls_rejected_before_connection(self):
        connect, runner = MagicMock(), MagicMock()
        with self.assertRaisesRegex(RuntimeError, "URLs must differ"):
            self.invoke(connect, runner, default=URL)
        connect.assert_not_called()
        runner.assert_not_called()

    def test_production_pilot_rejected(self):
        connect, runner = self.connection(pilot=(1,)), MagicMock()
        with self.assertRaisesRegex(RuntimeError, "Production pilot"):
            self.invoke(connect, runner)
        runner.assert_not_called()

    def test_changed_seed_rejected(self):
        connect, runner = self.connection(), MagicMock()
        with self.assertRaisesRegex(RuntimeError, "Scenario configuration mismatch"):
            self.invoke(connect, runner, seed=99)
        runner.assert_not_called()

    def test_interruption_stops_replay_and_retry_preserves_arguments(self):
        runner = MagicMock(side_effect=RuntimeError("injected interruption"))
        with self.assertRaisesRegex(RuntimeError, "injected interruption"):
            self.invoke(self.connection(), runner)
        self.assertEqual(runner.call_count, 1)
        first = runner.call_args
        runner.reset_mock(side_effect=True)
        self.invoke(self.connection(), runner)
        self.assertEqual(runner.call_count, 2)
        self.assertEqual(runner.call_args_list[0], first)
        self.assertEqual(runner.call_args_list[1].args[0], date(2025, 12, 2))

    def test_completed_day_returns_before_writes(self):
        connect = MagicMock()
        cursor = connect.return_value.__enter__.return_value.cursor.return_value.__enter__.return_value
        cursor.execute.return_value.fetchone.return_value = (1,)
        with patch.dict(os.environ, {"DATABASE_URL": URL}), patch.object(simulation.psycopg, "connect", connect):
            result = simulation.run(DAY, historical_opening=DAY)
        self.assertIn("already processed", result)
        self.assertEqual(cursor.execute.call_count, 3)

    def test_database_exception_reaches_transaction_context(self):
        connect = MagicMock()
        context = connect.return_value
        cursor = context.__enter__.return_value.cursor.return_value.__enter__.return_value
        cursor.execute.side_effect = RuntimeError("injected database failure")
        with patch.dict(os.environ, {"DATABASE_URL": URL}), patch.object(simulation.psycopg, "connect", connect):
            with self.assertRaisesRegex(RuntimeError, "injected database failure"):
                simulation.run(DAY, historical_opening=DAY)
        self.assertIs(context.__exit__.call_args.args[0], RuntimeError)

if __name__ == "__main__":
    unittest.main()
