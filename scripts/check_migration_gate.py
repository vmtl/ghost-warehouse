"""Read-only validation against a dedicated rehearsal database."""
import os
import sys
import psycopg

def main():
    with psycopg.connect(os.environ["MIGRATION_DATABASE_URL"], options="-c default_transaction_read_only=on -c statement_timeout=30000") as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT release_gate, blocking_columns, review_columns, failed_outputs FROM reporting.migration_release_gate")
            rows = cur.fetchall()
            if len(rows) != 1:
                print("HOLD: missing or ambiguous release assessment")
                return 1
            gate, blockers, reviews, failures = rows[0]
            print(f"Gate={gate}; blockers={blockers}; reviews={reviews}; failed outputs={failures}")
            return 0 if gate == "PASS" and blockers == reviews == failures == 0 else 1

if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception:
        print("HOLD: migration validation unavailable", file=sys.stderr)
        sys.exit(1)
