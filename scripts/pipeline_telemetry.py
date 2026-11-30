"""Record GitHub Actions stage lifecycle without touching inventory."""
import argparse
import os

STAGES = ('tests','operations','business_reviews','artifact_publication')
OUTCOMES = {'success':'SUCCESS','failure':'FAILURE','cancelled':'CANCELLED','skipped':'SKIPPED'}

def main():
    import psycopg
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('action',choices=('start','finish'))
    p.add_argument('stage',choices=STAGES)
    p.add_argument('--outcome',choices=OUTCOMES)
    a=p.parse_args()
    if a.action=='finish' and not a.outcome:
        p.error('--outcome required for finish')
    key=(os.environ['GITHUB_RUN_ID'],int(os.environ['GITHUB_RUN_ATTEMPT']),a.stage)
    with psycopg.connect(os.environ['DATABASE_URL'],connect_timeout=10) as conn:
        conn.execute("SET LOCAL statement_timeout = '10s'")
        if a.action=='start':
            conn.execute("INSERT INTO ghost.pipeline_runs(run_id,attempt,stage) VALUES (%s,%s,%s) ON CONFLICT DO NOTHING",key)
        else:
            status=OUTCOMES[a.outcome]
            conn.execute("""INSERT INTO ghost.pipeline_runs(run_id,attempt,stage,started_at,finished_at,status,timing_known)
                VALUES (%s,%s,%s,now(),now(),%s,false)
                ON CONFLICT(run_id,attempt,stage) DO UPDATE SET finished_at=now(),status=excluded.status,timing_known=ghost.pipeline_runs.timing_known AND excluded.status <> 'SKIPPED'
                WHERE ghost.pipeline_runs.status='RUNNING'""",(*key,status))
    print(f'Telemetry: {a.stage} {a.action} {a.outcome or ""}')

if __name__=='__main__':
    main()
