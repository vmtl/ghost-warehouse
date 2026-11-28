import 'server-only';
import { Pool } from 'pg';

export type Daily = {operating_date:string; opening_inventory:string; opening_backlog:number; new_orders:number; shipped_orders:number; shipped_units:string; closing_backlog:number; closing_inventory:string; units_received:string; units_deferred_receiving:string; purchase_orders_created:number; units_ordered:string; purchase_value:string; suppliers_deferred:number|null};
export type Backlog = {as_of_date:string|null;outstanding_orders:string;avg_age_hours:string|null;age_under_24h:string;age_24_to_72h:string;age_72h_plus:string};
export type FulfillmentDaily = {operating_date:string;net_backlog_growth:number;shipment_demand_pct:string|null};
export type PickingCapacity = {operating_date:string;pickers:string;scheduled_minutes:string;picked_orders:string;used_minutes:string;utilization_pct:string|null;uncovered_minutes:string};
export type Constraint = {sku:string;product_name:string;affected_orders:string;shortage_units:string;inbound_units:string;covered_units:string;uncovered_units:string;next_arrival:string|null;overdue_units:string};
export type Inventory = {products:string;out_of_stock:string;units:string;inventory_cost:string};
export type Fulfillment = {status:string;pending_reason:string;orders:string};
export type Procurement = {status:string;purchase_orders:string;units_ordered:string;units_received:string;units_outstanding:string;ordered_value:string};
export type Workforce = {department:string;shift:string;employees:string};
let pool:Pool|undefined;
export function getPool(){
  if(!pool){
    const uri=process.env.REPORTING_DATABASE_URL;
    if(!uri) throw new Error('Reporting configuration missing');
    const parsed=new URL(uri);
    if(decodeURIComponent(parsed.username)!=='ghost_web_app') throw new Error('Restricted reporting login required');
    parsed.searchParams.set('sslmode','verify-full');
    pool=new Pool({connectionString:parsed.toString(),max:2,connectionTimeoutMillis:8000,idleTimeoutMillis:10000,statement_timeout:10000});
    pool.on('error',()=>console.error('Reporting pool idle connection error'));
  }
  return pool;
}
export async function readSnapshot(includeBacklog=false){
  const client=await getPool().connect();
  try {
    await client.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
    const daily=(await client.query<Daily>('SELECT operating_date::text AS operating_date, opening_inventory, opening_backlog, new_orders, shipped_orders, shipped_units, closing_backlog, closing_inventory, units_received, units_deferred_receiving, purchase_orders_created, units_ordered, purchase_value, suppliers_deferred FROM reporting.daily ORDER BY operating_date DESC LIMIT 90')).rows.reverse();
    const inventory=(await client.query<Inventory>('SELECT * FROM reporting.inventory')).rows[0];
    const fulfillment=(await client.query<Fulfillment>('SELECT * FROM reporting.fulfillment ORDER BY status,pending_reason')).rows;
    const procurement=(await client.query<Procurement>('SELECT * FROM reporting.procurement ORDER BY status')).rows;
    const workforce=(await client.query<Workforce>('SELECT * FROM reporting.workforce ORDER BY department,shift')).rows;
    const backlog=includeBacklog?(await client.query<Backlog>('SELECT as_of_date::text, outstanding_orders, avg_age_hours, age_under_24h, age_24_to_72h, age_72h_plus FROM reporting.fulfillment_backlog')).rows[0]:undefined;
    const fulfillmentDaily=includeBacklog?(await client.query<FulfillmentDaily>('SELECT operating_date::text, net_backlog_growth, shipment_demand_pct FROM reporting.fulfillment_daily ORDER BY operating_date DESC LIMIT 90')).rows:[];
    const constraints=includeBacklog?(await client.query<Constraint>('SELECT sku,product_name,affected_orders,shortage_units,inbound_units,covered_units,uncovered_units,next_arrival::text,overdue_units FROM reporting.inventory_constraints ORDER BY shortage_units DESC,sku')).rows:[];
    const pickingCapacity=includeBacklog?(await client.query<PickingCapacity>('SELECT operating_date::text,pickers,scheduled_minutes,picked_orders,used_minutes,utilization_pct,uncovered_minutes FROM reporting.picking_capacity_daily ORDER BY operating_date DESC LIMIT 90')).rows:[];
    if(!inventory) throw new Error('Inventory report unavailable');
    await client.query('COMMIT');
    return {daily,inventory,fulfillment,procurement,workforce,backlog,fulfillmentDaily,constraints,pickingCapacity};
  } catch(error) { await client.query('ROLLBACK').catch(()=>{}); throw error; }
  finally {client.release();}
}
export type Snapshot=Awaited<ReturnType<typeof readSnapshot>>;
