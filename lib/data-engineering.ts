import 'server-only';
import { Pool } from 'pg';
let pool: Pool | undefined;
export function getAnalyticsPool(){
 if(pool)return pool;
 const u=new URL(process.env.ANALYTICS_DATABASE_URL??'');
 if(!['postgresql:','postgres:'].includes(u.protocol)||!['ep-billowing-wildflower-beib7nro.c-9.us-east-2.aws.neon.tech','ep-billowing-wildflower-beib7nro-pooler.c-9.us-east-2.aws.neon.tech'].includes(u.hostname)||decodeURIComponent(u.username)!=='ghost_web_app'||u.pathname!=='/neondb'||!u.password||(u.port&&u.port!=='5432'))throw new Error('Unexpected analytics target');
 pool=new Pool({host:u.hostname,port:5432,database:'neondb',user:'ghost_web_app',password:decodeURIComponent(u.password),ssl:{rejectUnauthorized:true},max:2,connectionTimeoutMillis:8000,idleTimeoutMillis:10000,statement_timeout:15000});
 pool.on('error',()=>console.error('Analytics pool error'));return pool;
}
const queries={
 inventory:'SELECT entity,entity_type,records FROM analytics.warehouse_inventory ORDER BY entity_type,entity',
 monitor:'SELECT * FROM analytics.etl_monitor',
 executions:'SELECT * FROM analytics.etl_recent_executions ORDER BY execution_id DESC LIMIT 50',
 rules:'SELECT * FROM analytics.quality_latest ORDER BY severity,rule_id',
 quality:'SELECT * FROM analytics.quality_history ORDER BY run_key DESC LIMIT 50',
 lineage:'SELECT * FROM analytics.etl_lineage ORDER BY target_name',
 relationships:'SELECT * FROM analytics.schema_relationships ORDER BY fact_table,foreign_key',
 snapshots:'SELECT * FROM analytics.inventory_snapshot_daily ORDER BY date_key DESC LIMIT 90'
} as const;
export type EngineeringRow=Record<string,unknown>;
export async function readEngineering(){
 const c=await getAnalyticsPool().connect();
 try{await c.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
 const data={} as Record<keyof typeof queries,EngineeringRow[]>;
 for(const k of Object.keys(queries) as (keyof typeof queries)[])data[k]=(await c.query<EngineeringRow>(queries[k])).rows;
 await c.query('COMMIT');return data;
 }catch(e){await c.query('ROLLBACK').catch(()=>{});throw e;}finally{c.release();}
}
