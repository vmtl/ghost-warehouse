"""Reconcile completed Actions attempts, including failed and cancelled jobs."""
import json
import os
from urllib.request import Request, urlopen
from datetime import datetime, timedelta, timezone

STAGES = {'Run automated tests':'tests','Execute warehouse operations':'operations','Generate business reviews':'business_reviews','Publish business review artifact':'artifact_publication'}
OUTCOMES = {'success':'SUCCESS','failure':'FAILURE','cancelled':'CANCELLED','skipped':'SKIPPED','timed_out':'FAILURE'}

def pages(path, key):
    base='https://api.github.com/repos/'+os.environ['GITHUB_REPOSITORY']+'/'
    for page in range(1,101):
        sep='&' if '?' in path else '?'
        req=Request(base+path+sep+f'per_page=100&page={page}',headers={'Authorization':'Bearer '+os.environ['GH_TOKEN'],'Accept':'application/vnd.github+json','X-GitHub-Api-Version':'2022-11-28'})
        with urlopen(req,timeout=30) as response:
            items=json.load(response)[key]
        yield from items
        if len(items)<100:
            return
    raise RuntimeError('Pagination limit exceeded')

def records(run, attempt, jobs):
    for job in jobs:
        if job['name']!='daily-operations' or job['status']!='completed':
            continue
        steps={s['name']:s for s in job.get('steps',[])}
        for name,stage in STAGES.items():
            s=steps.get(name)
            if s is None:
                continue
            status=OUTCOMES.get(s.get('conclusion'))
            if not status:
                continue
            start=s.get('started_at')
            end=s.get('completed_at')
            known=bool(start and end and status!='SKIPPED')
            fallback=end or start or job.get('completed_at')
            if not fallback:
                continue
            yield (str(run['id']),attempt,stage,start if known else fallback,end if known else fallback,status,known)

def main():
    import psycopg
    cutoff=(datetime.now(timezone.utc)-timedelta(days=30)).date().isoformat()
    count=0
    with psycopg.connect(os.environ['DATABASE_URL'],connect_timeout=10) as conn:
        for run in pages('actions/workflows/daily_operations.yml/runs?status=completed&created=%3E%3D'+cutoff,'workflow_runs'):
            for attempt in range(1,run['run_attempt']+1):
                jobs=pages(f'actions/runs/{run["id"]}/attempts/{attempt}/jobs','jobs')
                for row in records(run,attempt,jobs):
                    conn.execute("""INSERT INTO ghost.pipeline_runs(run_id,attempt,stage,started_at,finished_at,status,timing_known)
                    VALUES (%s,%s,%s,%s,%s,%s,%s)
                    ON CONFLICT(run_id,attempt,stage) DO UPDATE SET started_at=excluded.started_at,finished_at=excluded.finished_at,status=excluded.status,timing_known=excluded.timing_known""",row)
                    count+=1
    print(f'Reconciled {count} stage records')

if __name__=='__main__':
    main()
