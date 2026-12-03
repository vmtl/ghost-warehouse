import 'server-only';
import {experimentPool,type Mode} from './experiment-comparison';

type Checkpoint={operating_date:string;completed_at:string;checkpoint_gap_seconds:string|null;new_orders:string;shipped_orders:string;shipped_units:string;units_received:string;purchase_orders_created:string;checks:string;passed:string;failed:string;not_evaluated:string};
type GlobalAudit={check_name:string;status:string};
const dates=Array.from({length:30},(_,i)=>new Date(Date.UTC(2025,11,i+1))).filter(d=>d.getUTCDay()!==0).map(d=>d.toISOString().slice(0,10));
async function snapshot(mode:Mode){
 const client=await experimentPool(mode).connect();
 try{
  await client.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
  const rows=(await client.query<Checkpoint>("SELECT operating_date::text AS operating_date,completed_at::text AS completed_at,checkpoint_gap_seconds,new_orders,shipped_orders,shipped_units,units_received,purchase_orders_created,checks,passed,failed,not_evaluated FROM reporting.experiment_pipeline_checkpoints ORDER BY operating_date LIMIT 27")).rows;
  const global=(await client.query<GlobalAudit>("SELECT check_name,status FROM reporting.experiment_audit WHERE operating_date IS NULL ORDER BY check_name")).rows;
  const checkedAt=(await client.query<{now:string}>("SELECT now()::text AS now")).rows[0].now;
  await client.query('COMMIT');
  const contiguous=rows.length<=dates.length&&rows.every((r,i)=>r.operating_date===dates[i]);
  const sum=(k:keyof Checkpoint)=>rows.reduce((s,r)=>s+Number(r[k]??0),0);
  const checks=sum('checks')+global.length,passed=sum('passed')+global.filter(r=>r.status==='PASS').length;
  const audited=rows.length>0&&contiguous&&global.length===10&&global.every(r=>r.status==='PASS')&&rows.every(r=>Number(r.checks)===23&&Number(r.passed)===23);
  const last=rows.at(-1),next=contiguous?dates[rows.length]??null:null;
  const gaps=rows.slice(1).map(r=>Number(r.checkpoint_gap_seconds)).filter(v=>Number.isFinite(v)&&v>=0);
  const age=last?Math.max(0,(Date.parse(checkedAt)-Date.parse(last.completed_at))/1000):null;
  return {mode,checked_at:checkedAt,days:rows.length,expected_days:dates.length,last_date:last?.operating_date??null,last_completed_at:last?.completed_at??null,next_date:next,contiguous,audited,checks,passed,non_passing:checks-passed,complete:audited&&rows.length===dates.length,checkpoint_age_seconds:age,mean_checkpoint_gap_seconds:gaps.length?gaps.reduce((a,b)=>a+b,0)/gaps.length:null,orders:sum('new_orders'),shipped_orders:sum('shipped_orders'),shipped_units:sum('shipped_units'),received_units:sum('units_received'),purchase_orders:sum('purchase_orders_created'),daily:rows,global_audit:global};
 }catch(e){await client.query('ROLLBACK').catch(()=>{});throw e;}finally{client.release();}
}
export async function readPipelineMonitoring(){
 const modes=['control','optimized'] as const;
 const results=await Promise.allSettled(modes.map(snapshot));
 return {source:'database checkpoints',expected_days:dates.length,scenarios:results.map((r,i)=>r.status==='fulfilled'?{mode:modes[i],available:true as const,data:r.value}:{mode:modes[i],available:false as const,data:null}),github_status:'not_connected',workflow_url:'https://github.com/vmtl/ghost-warehouse/actions/workflows/dec2025_receiving_experiment.yml'};
}
