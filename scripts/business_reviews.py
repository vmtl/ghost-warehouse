"""Generate Markdown business reviews from completed operating days."""
import argparse
import os
from pathlib import Path
from decimal import Decimal

def render(rows):
    lines = ['# Ghost Warehouse | Business reviews', '', 'Synthetic operations; completed operating days only. Weekly and monthly periods may be partial.', '']
    for grain, label in [('day','DBR'),('week','WBR'),('month','MBR')]:
        periods = sorted((r for r in rows if r['grain']==grain), key=lambda r:r['period_start'])
        if not periods:
            lines += [f'## {label}', 'No completed operating days.', '']
            continue
        r = periods[-1]
        lines += [f'## {label} — {r["period_start"]}', f'Coverage: {r["first_operating_day"]} through {r["last_operating_day"]} ({r["operating_days"]} operating days).', '', '| KPI | Value |', '| --- | ---: |']
        for key in ('new_orders','shipped_orders','shipped_units','units_received','opening_inventory','closing_inventory','opening_backlog','closing_backlog','net_backlog_growth','purchase_value','shipment_to_demand_pct'):
            v=r[key]
            value='N/A' if v is None else (f'${v:,.2f}' if key=='purchase_value' else f'{v:,.2f}%' if key.endswith('_pct') else f'{v:,}')
            lines.append(f'| {key.replace("_"," ").title()} | {value} |')
        lines += ['', '### Management summary', f'Backlog changed by {r["closing_backlog"]-r["opening_backlog"]:+,} orders.']
        if r['net_backlog_growth']>0:
            lines.append('Exception: demand exceeded shipments; investigate inventory constraints and fulfillment capacity.')
        if r['closing_inventory']<r['opening_inventory']:
            lines.append('Inventory declined; review replenishment coverage.')
        if r['closing_backlog']-r['opening_backlog']!=r['net_backlog_growth']:
            lines.append('Exception: backlog movement does not reconcile to demand less shipments.')
        if len(periods)>1:
            p=periods[-2]
            lines += ['', f'Previous observed period: {p["period_start"]} ({p["operating_days"]} operating days).']
            for key in ('new_orders','shipped_orders'):
                delta=Decimal(r[key])/r['operating_days']-Decimal(p[key])/p['operating_days']
                lines.append(f'- {key.replace("_"," ").title()} per operating day change: {delta:+.2f}')
        else:
            lines.append('No prior observed period available for comparison.')
        lines.append('')
    return '\n'.join(lines)

def main():
    import psycopg
    from psycopg.rows import dict_row
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output',default='reports/business_reviews.md')
    args=parser.parse_args()
    with psycopg.connect(os.environ['DATABASE_URL'],row_factory=dict_row) as conn:
        conn.execute('SET TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY')
        rows=conn.execute('SELECT * FROM reporting.business_reviews ORDER BY grain,period_start').fetchall()
    path=Path(args.output)
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(render(rows),encoding='utf-8')
    print(f'Generated {path}')

if __name__=='__main__':
    main()
