import 'server-only';
import {getPool} from './reporting';
import {field,type Filters} from './explorers';
export async function intelligence(section:string,f:Filters){
 const c=await getPool().connect();
 try{
 await c.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
 let result;
 if(section==='suppliers'){
 const q=field(f,'q'), code=field(f,'supplier');
 const rows=(await c.query("SELECT * FROM reporting.supplier_scorecard WHERE $1='' OR strpos(lower(concat_ws(' ',supplier_code,supplier_name,primary_manufacturer)),lower($1))>0 ORDER BY supplier_name",[q])).rows;
 const selected=rows.find(r=>r.supplier_code===code);
 const orders=selected?(await c.query("SELECT *,ordered_on::text AS ordered_on,expected_delivery_on::text AS expected_delivery_on,last_receipt_on::text AS last_receipt_on FROM reporting.supplier_orders WHERE supplier_code=$1 ORDER BY ordered_on DESC,po_number LIMIT 100",[code])).rows:[];
 result={kind:'suppliers' as const,rows,selected,orders,q};
 }else if(section==='employees'){
 const q=field(f,'q'),department=field(f,'department'),shift=field(f,'shift');
 const rows=(await c.query("SELECT * FROM reporting.employee_activity WHERE ($1='' OR strpos(lower(concat_ws(' ',employee_id,employee_name,job_title)),lower($1))>0) AND ($2='' OR department=$2) AND ($3='' OR shift=$3) ORDER BY employee_id",[q,department,shift])).rows;
 const departments=(await c.query('SELECT DISTINCT department FROM reporting.employee_activity ORDER BY department')).rows.map(r=>String(r.department));
 result={kind:'employees' as const,rows,q,department,shift,departments};
 }else{
 const checks=(await c.query('SELECT * FROM reporting.integrity_checks ORDER BY check_name')).rows;
 const runs=(await c.query("SELECT operating_date::text AS operating_date,completed_at::text AS completed_at,new_orders,shipped_orders,units_received,purchase_orders_created FROM reporting.pipeline_history ORDER BY operating_date DESC LIMIT 90")).rows;
 result={kind:'quality' as const,checks,runs};
 }
 await c.query('COMMIT');return result;
 }catch(e){await c.query('ROLLBACK').catch(()=>{});throw e;}finally{c.release();}
}
