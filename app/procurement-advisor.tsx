import {getPool} from '../lib/reporting';
type Params=Record<string,string|string[]|undefined>;
type Line={sku:string;supplier_id:string;requested_units:string;allocated_units:string;unit_cost:string};
const money=(n:number)=>n.toLocaleString('en-US',{style:'currency',currency:'USD'});
export async function ProcurementAdvisor({params}:{params:Params}){
 const fields=[{key:'budget',label:'Budget (USD)',value:250000,max:10000000,step:0.01},{key:'demand',label:'Backlog multiplier',value:1,max:5,step:0.01},{key:'receipts',label:'Expected receipt fraction',value:1,max:1,step:0.01},{key:'safety',label:'Safety stock operating days',value:0,max:30,step:1}];
 const values=fields.map(f=>{const raw=params[f.key];return raw===undefined?f.value:typeof raw==='string'&&/^\d+(\.\d{1,2})?$/.test(raw)?Number(raw):NaN;});
 const valid=fields.every((f,i)=>Number.isFinite(values[i])&&values[i]>=0&&values[i]<=f.max&&(f.key!=='safety'||Number.isInteger(values[i])));
 let rows:Line[]|undefined;let history:number|undefined;
 if(valid&&params.run==='1'){
  try{const client=await getPool().connect();try{
   await client.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
   history=(await client.query('SELECT count(*)::int AS days FROM reporting.daily')).rows[0].days;
   rows=(await client.query<Line>('SELECT * FROM reporting.procurement_redistributed_plan($1::numeric,$2::numeric,$3::numeric,$4::numeric) ORDER BY allocated_units DESC,sku',values)).rows;
   await client.query('COMMIT');
  }catch{rows=undefined;await client.query('ROLLBACK').catch(()=>{});}finally{client.release();}}catch{rows=undefined;}
 }
 const spend=rows?.reduce((a,r)=>a+Number(r.allocated_units)*Number(r.unit_cost),0)??0;
 const requested=rows?.reduce((a,r)=>a+Number(r.requested_units),0)??0;
 const allocated=rows?.reduce((a,r)=>a+Number(r.allocated_units),0)??0;
 return <section className="panel"><h2>Procurement scenario advisor</h2><p>Advisory only. No purchase orders are created. Backlog scaling and receipt availability are hypothetical assumptions, not forecasts.</p>
 <form className="explorer-form" action="/prescriptive"><input type="hidden" name="run" value="1"/>{fields.map((f,i)=><label key={f.key}>{f.label}<input name={f.key} type="number" min="0" max={f.max} step={f.step} required defaultValue={Number.isFinite(values[i])?values[i]:f.value}/></label>)}<button>Run scenario</button></form>
 {!valid?<p role="alert">Invalid scenario parameters. Use the displayed limits.</p>:params.run==='1'&&!rows?<p role="alert">Procurement reporting unavailable. No fallback estimates displayed.</p>:rows?<><p>Completed operating days: {history}. Safety buffer requires at least seven training days per SKU; unavailable buffers are omitted.</p><div className="metrics">{[['Eligible requested units',requested.toLocaleString()],['Recommended units',allocated.toLocaleString()],['Estimated expenditure',money(spend)],['Unused budget',money(Math.max(0,values[0]-spend))]].map(([label,value])=><article className="metric" key={label}><span>{label}</span><strong>{value}</strong></article>)}</div><p>Eligible candidates only; missing supplier or cost records are excluded. Greedy supplier-group allocation is not globally optimal. Estimated purchases do not guarantee timely fulfillment.</p><div className="table-scroll"><table><thead><tr>{['SKU','Supplier ID','Requested','Recommended','Unit cost'].map(h=><th key={h}>{h}</th>)}</tr></thead><tbody>{rows.slice(0,100).map(r=><tr key={r.sku}><td>{r.sku}</td><td>{r.supplier_id}</td><td>{r.requested_units}</td><td>{r.allocated_units}</td><td>{money(Number(r.unit_cost))}</td></tr>)}</tbody></table></div><p>Showing {Math.min(rows.length,100)} of {rows.length} eligible candidates. Totals include all candidates.</p></>:<p>Set assumptions and run a scenario to view recommendations.</p>}</section>;
}
