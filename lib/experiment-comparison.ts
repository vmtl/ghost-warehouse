import 'server-only';
import {Pool} from 'pg';

const configs={
 control:['EXPERIMENT_CONTROL_DATABASE_URL','ep-soft-dew-bekl83xl'],
 optimized:['EXPERIMENT_OPTIMIZED_DATABASE_URL','ep-icy-smoke-beayyzzc'],
} as const;
export type Mode=keyof typeof configs;
type Row={operating_date:string;demand_fingerprint:string|null;[key:string]:string|number|null};
type Audit={operating_date:string|null;check_name:string;status:string};
const pools:Partial<Record<Mode,Pool>>={};
export function experimentPool(mode:Mode){
 if(pools[mode])return pools[mode]!;
 const [key,endpoint]=configs[mode],url=new URL(process.env[key]??'');
 if(!['postgresql:','postgres:'].includes(url.protocol)||![endpoint+'.c-9.us-east-2.aws.neon.tech',endpoint+'-pooler.c-9.us-east-2.aws.neon.tech'].includes(url.hostname)||decodeURIComponent(url.username)!=='ghost_web_app'||url.pathname!=='/neondb'||!url.password||(url.port&&url.port!=='5432'))throw Error('Unexpected experiment connection');
 const p=new Pool({host:url.hostname,port:5432,database:'neondb',user:'ghost_web_app',password:decodeURIComponent(url.password),ssl:{rejectUnauthorized:true},max:2,connectionTimeoutMillis:8000,idleTimeoutMillis:10000,statement_timeout:20000});
 p.on('error',()=>console.error('Experiment reporting pool error'));
 return pools[mode]=p;
}
async function read(mode:Mode){
 const c=await experimentPool(mode).connect();
 try{
  await c.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
  const daily=(await c.query<Row>('SELECT operating_date::text AS operating_date,new_orders,shipped_orders,shipped_units,closing_backlog,closing_inventory,units_received,units_deferred_receiving,purchase_orders_created,units_ordered,purchase_value,revenue,modeled_operating_income,pick_minutes,route_ft,pick_tasks,demand_fingerprint FROM reporting.experiment_daily ORDER BY operating_date LIMIT 27')).rows;
  const audit=(await c.query<Audit>('SELECT operating_date::text AS operating_date,check_name,status FROM reporting.experiment_audit')).rows;
  const storage=(await c.query<Row>("SELECT operating_date::text AS operating_date,occupied_locations,empty_locations,volume_utilization_pct,location_occupancy_pct,occupied_volume_m3,unused_volume_m3,over_capacity_locations,mixed_sku_locations,locations_per_sku,CASE WHEN reconciled THEN 1 ELSE 0 END AS storage_valid FROM reporting.experiment_storage_daily ORDER BY operating_date LIMIT 27")).rows;
  await c.query('COMMIT');return {daily,audit,storage};
 }catch(e){await c.query('ROLLBACK').catch(()=>{});throw e;}finally{c.release();}
}
const calendar=Array.from({length:30},(_,i)=>new Date(Date.UTC(2025,11,i+1))).filter(d=>d.getUTCDay()!==0).map(d=>d.toISOString().slice(0,10));
function inspect(s:Awaited<ReturnType<typeof read>>){
 const dates=s.daily.map(d=>d.operating_date);
 const contiguous=dates.length<=calendar.length&&dates.every((d,i)=>d===calendar[i]);
 const failures=s.audit.filter(a=>a.status!=='PASS').length;
 const expected=10+23*dates.length;
 const perDay=dates.every(d=>s.audit.filter(a=>a.operating_date===d).length===23);
 const global=s.audit.filter(a=>a.operating_date===null).length===10;
 const audited=dates.length>0&&contiguous&&failures===0&&s.audit.length===expected&&perDay&&global;
 return {days:dates.length,last:dates.at(-1)??null,contiguous,audited,checks:s.audit.length,failures};
}
const storageMetrics=[
 ['occupied_locations','Occupied eligible storage locations','count'],['empty_locations','Empty eligible storage locations','count'],['volume_utilization_pct','Volume utilization','percent'],['location_occupancy_pct','Location occupancy','percent'],['occupied_volume_m3','Occupied volume (m³)','decimal'],['unused_volume_m3','Unused nominal volume (m³)','decimal'],['over_capacity_locations','Aggregate capacity violations','count'],['mixed_sku_locations','Mixed-SKU locations','count'],['locations_per_sku','Locations per stocked SKU','decimal'],
] as const;
const metrics=[
 ['new_orders','Customer orders','count'],['shipped_orders','Shipped orders','count'],['fulfillment_pct','Shipments / incoming demand','percent'],
 ['shipped_units','Units shipped','count'],['closing_backlog','Closing backlog','count'],['closing_inventory','Closing inventory','count'],
 ['units_received','Units received','count'],['units_deferred_receiving','Deferred receiving units (daily sum)','count'],
 ['purchase_orders_created','Purchase orders created','count'],['units_ordered','Units ordered','count'],['purchase_value','Procurement commitments','money'],
 ['revenue','Revenue','money'],['modeled_operating_income','Modeled operating income','money'],
 ['pick_productivity','Tasks / modeled pick hour','decimal'],['route_ft','Modeled pick distance (ft)','count'],
] as const;
function metric(rows:Row[],key:string):number|null{
 if(!rows.length)return null;
 const sum=(k:string)=>rows.some(r=>r[k]==null||!Number.isFinite(Number(r[k])))?null:rows.reduce((a,r)=>a+Number(r[k]),0);
 if(key==='fulfillment_pct'||key==='pick_productivity'){
  const numerator=sum(key==='fulfillment_pct'?'shipped_orders':'pick_tasks'),denominator=sum(key==='fulfillment_pct'?'new_orders':'pick_minutes');
  return numerator===null||denominator===null||denominator<=0?null:numerator/denominator*(key==='fulfillment_pct'?100:60);
 }
 if(key==='closing_backlog'||key==='closing_inventory'){const v=rows.at(-1)?.[key];return v==null?null:Number(v);}
 return sum(key);
}
export async function readExperiment(){
 const [c,o]=await Promise.all([read('control'),read('optimized')]);
 const control=inspect(c),optimized=inspect(o);
 const common=control.contiguous&&optimized.contiguous?Math.min(control.days,optimized.days):0;
 const a=c.daily.slice(0,common),b=o.daily.slice(0,common);
 const demandMatches=common>0&&a.every((r,i)=>!!r.demand_fingerprint&&r.demand_fingerprint===b[i].demand_fingerprint&&Number(r.new_orders)===Number(b[i].new_orders));
 const comparable=control.audited&&optimized.audited&&demandMatches;
 const final=comparable&&common===calendar.length;
 const comparisons=metrics.map(([key,label,format])=>{
  const cv=metric(a,key),ov=metric(b,key),delta=comparable&&cv!==null&&ov!==null?ov-cv:null;
  return {key,label,format,control:cv,optimized:ov,delta,relative_pct:delta!==null&&cv!==null&&cv>0&&ov!==null&&ov>=0&&format!=='percent'?100*delta/cv:null};
 });
 const daily=a.map((r,i)=>({date:r.operating_date,control_shipped:Number(r.shipped_orders),optimized_shipped:Number(b[i].shipped_orders),control_backlog:Number(r.closing_backlog),optimized_backlog:Number(b[i].closing_backlog),control_received:Number(r.units_received),optimized_received:Number(b[i].units_received)}));
 const sa=c.storage.slice(0,common),sb=o.storage.slice(0,common);
 const storageValid=comparable&&sa.length===common&&sb.length===common&&sa.every((r,i)=>r.operating_date===a[i].operating_date&&sb[i].operating_date===a[i].operating_date&&Number(r.storage_valid)===1&&Number(sb[i].storage_valid)===1);
 const storage=storageMetrics.map(([key,label,format])=>{
  const value=(rows:Row[])=>{const v=rows.at(-1)?.[key];return storageValid&&v!=null?Number(v):null;};
  const cv=value(sa),ov=value(sb);
  return {key,label,format,control:cv,optimized:ov,delta:cv!==null&&ov!==null?ov-cv:null};
 });
 const storageDaily=storageValid?sa.map((r,i)=>({date:r.operating_date,control:Number(r.volume_utilization_pct),optimized:Number(sb[i].volume_utilization_pct)})):[];
 return {storage,storage_valid:storageValid,storage_daily:storageDaily,control,optimized,expected_days:calendar.length,common_days:common,through:a.at(-1)?.operating_date??null,demand_matches:demandMatches,comparable,final,comparisons,daily};
}
