import 'server-only';
import { getAnalyticsPool } from './data-engineering';
import icqaArchive from '../data/portfolio/icqa-integration.json';

const queries = {
  operations: {
    summary: 'SELECT * FROM ghost.operations_dashboard_summary',
    daily: 'SELECT * FROM ghost.operations_dashboard_daily ORDER BY operating_date DESC LIMIT 90',
  },
  icqa: {
    summary: 'SELECT * FROM ghost.icqa_dashboard_summary',
    daily: 'SELECT * FROM ghost.icqa_daily_metrics ORDER BY operating_date DESC LIMIT 90',
    investigations: 'SELECT cycle_count_id, product_id, location_id, variance FROM ghost.icqa_open_investigations ORDER BY cycle_count_id LIMIT 500',
  },
  receiving: {
    summary: 'SELECT * FROM ghost.receiving_dashboard_summary',
    daily: 'SELECT * FROM ghost.receiving_daily_metrics ORDER BY operating_date DESC LIMIT 90',
    purchase_orders: 'SELECT * FROM ghost.receiving_po_status ORDER BY expected_delivery_on, purchase_order_id LIMIT 500',
  },
} as const;
export type Module = keyof typeof queries;
export function isModule(value: string): value is Module {
  return Object.prototype.hasOwnProperty.call(queries, value);
}
export type MetricRow = Record<string, string | number | boolean | null | Date>;
export type ModuleSnapshot = {source?: string; through?: string; summary: MetricRow; daily: MetricRow[]; investigations?: MetricRow[]; purchase_orders?: MetricRow[]};
export async function readModule(module:Module):Promise<ModuleSnapshot> {
  if(module==='icqa') return {...icqaArchive.snapshot, source:icqaArchive.source, through:icqaArchive.through};
  const client=await getAnalyticsPool().connect();
  try {
    await client.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
    const result:Record<string,MetricRow | MetricRow[]>={};
    for(const [key,sql] of Object.entries(queries[module])) {
      const rows=(await client.query<MetricRow>(sql)).rows;
      if(key==='summary' && rows.length!==1) throw new Error('Missing summary');
      result[key]=key==='summary'?rows[0]:rows;
    }
    const date=(await client.query<{through:string|null}>('SELECT max(operating_date)::text AS through FROM ghost.operations_dashboard_daily')).rows[0].through;
    if(!result.summary||Array.isArray(result.summary)||!Array.isArray(result.daily))throw new Error('Invalid reporting snapshot');
    const snapshot:ModuleSnapshot={summary:result.summary,daily:result.daily};
    if(Array.isArray(result.purchase_orders))snapshot.purchase_orders=result.purchase_orders;
    await client.query('COMMIT');
    return {...snapshot, source:'Dimensional warehouse / optimized historical simulation', through:date??undefined};
  } catch(e) {await client.query('ROLLBACK').catch(()=>{});throw e;}
  finally {client.release();}
}
