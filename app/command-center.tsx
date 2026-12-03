import Link from 'next/link';
import {readModule,type Module,type MetricRow} from '../lib/command-center';

const modules: {id:Module;label:string;description:string}[]=[
  {id:'operations',label:'Operations',description:'Order flow, backlog, inventory and modeled picking productivity.'},
  {id:'icqa',label:'ICQA',description:'Cycle counts, inventory accuracy and discrepancy investigations.'},
  {id:'receiving',label:'Receiving',description:'Inbound receipts, outstanding purchase orders and storage destinations.'},
];
const cards:Record<Module,[string,string][]> = {
  operations:[['total_new_orders','New orders'],['total_shipped_orders','Shipped orders'],['latest_closing_backlog','Outstanding orders'],['latest_closing_inventory','Closing inventory'],['total_received_units','Units received'],['total_deferred_receiving_units','Deferred units']],
  icqa:[['total_assignments','Assignments'],['completed_counts','Completed counts'],['pending_counts','Pending counts'],['open_investigations','Open investigations'],['resolved_investigations','Resolved investigations'],['inventory_count_accuracy_pct','Inventory accuracy']],
  receiving:[['units_received','Units received'],['outstanding_units','Outstanding units'],['overdue_purchase_orders','Overdue purchase orders'],['destination_locations','Receipt destinations']],
};
const dailyFields:Record<Module,[string,string][]> = {
  operations:[['operating_date','Date'],['new_orders','Orders'],['shipped_orders','Shipped'],['closing_backlog','Backlog'],['available_order_clearance_pct','Clearance %'],['completed_pick_tasks','Pick tasks'],['tasks_per_estimated_pick_hour','Tasks / modeled hour']],
  icqa:[['operating_date','Date'],['counts_completed','Completed'],['count_accuracy_pct','Accuracy %'],['shortage_units','Shortage units'],['overage_units','Overage units']],
  receiving:[['operating_date','Date'],['receipt_lines','Receipt lines'],['units_received','Units received'],['late_received_units','Late units'],['destination_locations','Destinations']],
};
function display(value:MetricRow[string]|undefined,key:string) {
  if(value==null)return 'Not measured';
  if(value instanceof Date)return value.toISOString().slice(0,10);
  if(key.includes('date')||key.endsWith('_on'))return String(value).slice(0,10);
  if(key.endsWith('_pct'))return Number(value).toFixed(2)+'%';
  if(typeof value==='number'||(typeof value==='string'&&/^-?\d+(\.\d+)?$/.test(value)))return Number(value).toLocaleString('en-US',{maximumFractionDigits:2});
  return String(value);
}
function DataTable({title,rows,fields}:{title:string;rows:MetricRow[];fields:[string,string][]}){
  return <section className="panel"><h2>{title}</h2>{rows.length?<div className="table-scroll"><table><thead><tr>{fields.map(([key,label])=><th key={key}>{label}</th>)}</tr></thead><tbody>{rows.map((r,i)=><tr key={i}>{fields.map(([key])=><td key={key}>{display(r[key],key)}</td>)}</tr>)}</tbody></table></div>:<p>No records available.</p>}</section>;
}
export async function CommandCenter({module}:{module?:Module}){
  const selected=modules.find(m=>m.id===module);
  const data=module?await readModule(module).catch(()=>null):null;
  return <main style={{maxWidth:1100,margin:'auto',padding:24}}><header><div><div className="eyebrow">GHOST / COMMAND CENTER</div><h1>{selected?.label??'Warehouse Command Center'}</h1><p>{selected?.description??'Integrated warehouse operations intelligence'}</p></div><Link href="/">Portfolio overview</Link></header>
  <nav aria-label="Command Center navigation" style={{display:'flex',gap:16,flexWrap:'wrap',margin:'16px 0 24px'}}><Link href="/command-center">Command Center</Link>{modules.map(m=><Link key={m.id} href={'/'+m.id} aria-current={module===m.id?'page':undefined}>{m.label}</Link>)}<Link href="/experiment-comparison">Receiving optimization study</Link><Link href="/pipeline-monitoring">Pipeline Control Center</Link><Link href="/data-engineering">Data Engineering</Link><Link href="/predictive-analytics">Predictive Analytics</Link></nav>
  <p className="muted">{data?`${data.source} · through ${data.through??'unavailable'} · synthetic data · read-only`: 'Historical analytics and archived evidence · synthetic data · read-only'}</p>
  {!module?<div className="metrics">{modules.map(m=><article className="metric" key={m.id}><h2>{m.label}</h2><p>{m.description}</p><Link href={'/'+m.id}>Open {m.label}</Link></article>)}<article className="metric"><h2>Receiving optimization study</h2><p>Compare reconciled control and optimized scenarios across matching operating dates.</p><Link href="/experiment-comparison">Open comparison</Link></article><article className="metric"><h2>Pipeline Control Center</h2><p>Monitor committed replay checkpoints, reconciliation and recovery readiness.</p><Link href="/pipeline-monitoring">Open pipeline monitoring</Link></article><article className="metric"><h2>Data Engineering</h2><p>Explore the dimensional warehouse, ETL checkpoints, data quality and lineage.</p><Link href="/data-engineering">Open Data Engineering</Link></article><article className="metric"><h2>Predictive Analytics</h2><p>Forecast evaluation, stockout risk and advisory replenishment recommendations.</p><Link href="/predictive-analytics">Open Predictive Analytics</Link></article></div>:!data?<section className="panel" role="alert"><h2>Reporting unavailable</h2><p>The designated reporting source could not be read. No results have been assumed.</p></section>:<>
  <div className="metrics">{cards[module].map(([key,label])=><article className="metric" key={key}><span>{label}</span><strong>{display(data.summary[key],key)}</strong></article>)}</div>
  {module==='icqa'&&<p>Archived one-day integration test: 25 planned assignments; no physical count observations. Accuracy is not measured. Resolved discrepancies do not count as exact matches.</p>}
  {module==='receiving'&&<p>Overdue purchase orders are evaluated against the latest completed simulated operating date.</p>}
  {module==='operations'&&<p>Picking productivity uses modeled, not observed, picking time.</p>}
  <DataTable title="Daily metrics" rows={data.daily} fields={dailyFields[module]}/>
  {module==='icqa'&&<DataTable title="Open investigations" rows={data.investigations??[]} fields={ [['cycle_count_id','Count ID'],['product_id','Product'],['location_id','Location'],['variance','Variance (units)']]}/>}
  {module==='receiving'&&<DataTable title="Purchase orders (up to 500)" rows={data.purchase_orders??[]} fields={ [['po_number','PO'],['supplier_id','Supplier'],['expected_delivery_on','Expected'],['units_ordered','Ordered'],['units_received','Received'],['units_outstanding','Outstanding']]}/>}
  </>}
  <footer>Ghost Warehouse · Fictional warehouse · Not affiliated with BMW</footer></main>;
}
