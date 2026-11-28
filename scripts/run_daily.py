"""Process every missing completed Ghost Warehouse operating day in date order.
Default cutoff: yesterday in America/Chicago. Sundays are closed.
Run with --preview to inspect the plan without writes.
"""
import argparse
import os
from datetime import date, datetime, timedelta
from zoneinfo import ZoneInfo

TZ = ZoneInfo('America/Chicago')
FIRST_DAY = date(2026, 11, 24)


def operating_dates(start, through):
    result = []
    while start <= through:
        if start.weekday() != 6:
            result.append(start)
        start += timedelta(days=1)
    return result


def missing_days(history, through):
    """Reject gaps in committed history; never rewind a completed day."""
    if not history:
        raise RuntimeError('No daily history. Complete the initialized November 24 baseline first.')
    history = sorted(history)
    last = history[-1]
    if history != operating_dates(FIRST_DAY, last):
        raise RuntimeError('Daily history is not contiguous; investigate before proceeding.')
    return operating_dates(last + timedelta(days=1), through)


def completed_yesterday(now=None):
    now = datetime.now(TZ) if now is None else now.astimezone(TZ)
    return now.date() - timedelta(days=1)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--preview', action='store_true', help='Show planned dates without processing them')
    parser.add_argument('--through', type=date.fromisoformat, help='Optional earlier cutoff (YYYY-MM-DD)')
    args = parser.parse_args()
    yesterday = completed_yesterday()
    through = args.through or yesterday
    if through > yesterday:
        parser.error(f'Cutoff cannot exceed yesterday ({yesterday}) in America/Chicago')

    import psycopg
    with psycopg.connect(os.environ['DATABASE_URL']) as conn, conn.cursor() as c:
        c.execute('SET TRANSACTION ISOLATION LEVEL REPEATABLE READ, READ ONLY')
        history = [row[0] for row in c.execute('SELECT operating_date FROM ghost.daily_operations ORDER BY operating_date')]
        days = missing_days(history, through)
    print(f'Last completed operating day: {history[-1]}')
    print(f'Processing cutoff: {through}')
    if not days:
        print('No missing operating days; no changes made.')
        return
    print(f'Missing operating days: {len(days)}')
    for day in days:
        print(f'  {day}')
    if args.preview:
        print('Preview only; no changes made.')
        return
    from simulate_day import run
    for day in days:
        # The daily engine commits one date atomically and rejects duplicate dates.
        # An exception stops the loop; a later invocation resumes from committed history.
        print(run(day), flush=True)
    print('Catch-up complete.')


if __name__ == '__main__':
    main()
