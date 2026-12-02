import 'server-only';
import { Pool } from 'pg';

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
let pool: Pool | undefined;
function getPool() {
  if (!pool) {
    const uri = process.env.COMMAND_CENTER_DATABASE_URL;
    if (!uri) throw new Error('Isolated reporting configuration missing');
    const url = new URL(uri);
    if (url.protocol !== 'postgresql:' && url.protocol !== 'postgres:') throw new Error('Invalid connection protocol');
    if (!['ep-icy-king-beoea57o.c-9.us-east-2.aws.neon.tech','ep-icy-king-beoea57o-pooler.c-9.us-east-2.aws.neon.tech'].includes(url.hostname)
      || decodeURIComponent(url.username) !== 'ghost_web_app' || url.pathname !== '/neondb') throw new Error('Unexpected reporting target');
    // Reconstruct the connection so URI options cannot override the target.
    pool = new Pool({host:url.hostname, port:5432, database:'neondb', user:'ghost_web_app',
      password:decodeURIComponent(url.password), ssl:{rejectUnauthorized:true},
      max:2, connectionTimeoutMillis:8000, idleTimeoutMillis:10000, statement_timeout:10000});
    pool.on('error',()=>console.error('Command Center pool error'));
  }
  return pool;
}
export type MetricRow = Record<string, string | number | boolean | null | Date>;
export type ModuleSnapshot = {summary: MetricRow; daily: MetricRow[]; investigations?: MetricRow[]; purchase_orders?: MetricRow[]};
export async function readModule(module:Module):Promise<ModuleSnapshot> {
  const client=await getPool().connect();
  try {
    await client.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
    const result:Record<string,MetricRow | MetricRow[]>={};
    for(const [key,sql] of Object.entries(queries[module])) {
      const rows=(await client.query<MetricRow>(sql)).rows;
      if(key==='summary' && rows.length!==1) throw new Error('Missing summary');
      result[key]=key==='summary'?rows[0]:rows;
    }
    await client.query('COMMIT');
    return result as ModuleSnapshot;
  } catch(e) {await client.query('ROLLBACK').catch(()=>{});throw e;}
  finally {client.release();}
}
