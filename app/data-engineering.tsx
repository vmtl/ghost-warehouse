import Link from 'next/link';
import {readEngineering,type EngineeringRow} from '../lib/data-engineering';
const fmt=(v:unknown):string=>v==null?'—':v instanceof Date?v.toISOString():Array.isArray(v)?v.join(', '):typeof v==='object'?JSON.stringify(v):typeof v==='number'||(typeof v==='string'&&/^-?\d+(\.\d+)?$/.test(v))?Number(v).toLocaleString('en-US',{maximumFractionDigits:2}):String(v);
function Table({title,rows,fields}:{title:string;rows:EngineeringRow[];fields:string[]}){
 return <section className="panel"><h2>{title}</h2>{rows.length?<div className="table-scroll"><table><thead><tr>{fields.map(f=><th key={f}>{f.replaceAll('_',' ')}</th>)}</tr></thead><tbody>{rows.map((r,i)=><tr key={i}>{fields.map(f=><td key={f}>{fmt(r[f])}</td>)}</tr>)}</tbody></table></div>:<p>No records available.</p>}</section>
}
export async function DataEngineering(){
 const d=await readEngineering().catch(()=>null);
 const q=d?.quality[0],m=d?.monitor[0];
 return <main style={{maxWidth:1200,margin:'auto',padding:24}}><header><div><div className="eyebrow">GHOST / DATA ENGINEERING</div><h1>Data Warehouse & Quality Center</h1><p>Dimensional architecture, ETL observability, source-to-target lineage and validation history</p></div><Link href="/">Portfolio overview</Link></header>
 <nav style={{display:'flex',gap:16,flexWrap:'wrap',margin:'16px 0'}}><a href="#warehouse">Warehouse explorer</a><a href="#etl">ETL monitor</a><a href="#quality">Quality center</a><a href="#lineage">Lineage</a><a href="#schema">Schema explorer</a><Link href="/predictive-analytics">Predictive Analytics</Link></nav>
 <p className="muted">Isolated dimensional warehouse laboratory · Synthetic data · Read-only · Quality results are persisted evaluations, not a live health check.</p>
 {!d?<section className="panel" role="alert"><h2>Warehouse reporting unavailable</h2><p>No results have been assumed.</p></section>:<>
 <div className="metrics">{[['Analytical records',d.inventory.reduce((s,r)=>s+Number(r.records),0)],['Model tables',d.inventory.length],['Latest quality rules passed',q?fmt(q.passed)+' / '+fmt(q.rules):'Not evaluated'],['Warehouse checkpoint',m?.through_date?String(m.through_date).slice(0,10):'—'],['Pending source days',m?.pending_days],['Lineage definitions',d.lineage.length]].map(([label,value])=><article className="metric" key={String(label)}><span>{String(label)}</span><strong>{fmt(value)}</strong></article>)}</div>
 <div id="warehouse"><Table title="Warehouse explorer" rows={d.inventory} fields={['entity','entity_type','records']}/></div>
 <div id="etl"><Table title="ETL checkpoint" rows={d.monitor} fields={['pipeline_name','through_date','source_through','pending_days','status','updated_at']}/><Table title="Recent ETL executions" rows={d.executions} fields={['execution_id','status','started_at','finished_at','from_exclusive','through_date','loaded_counts','error_class']}/></div>
 <div id="quality"><Table title="Persisted data quality evaluations" rows={d.quality} fields={['run_key','evaluated_at','source_through','warehouse_through','rules','passed','failed','not_evaluated']}/><Table title="Latest rule results" rows={d.rules} fields={['rule_id','quality_dimension','severity','status','description']}/></div>
 <div id="lineage"><Table title="Source-to-target lineage" rows={d.lineage} fields={['target_name','grain','source_relations','event_date_rule','transformation']}/></div>
 <div id="schema"><Table title="Schema explorer — actual foreign keys" rows={d.relationships} fields={['fact_table','foreign_key','referenced_table','referenced_key']}/></div>
 <Table title="Historical inventory snapshots" rows={d.snapshots} fields={['date_key','stocked_skus','zero_stock_skus','closing_units','inventory_value','ordered_units','shipped_units','received_units']}/>
 </>}<footer>Ghost Warehouse · Fictional warehouse · Not affiliated with BMW</footer></main>
}
