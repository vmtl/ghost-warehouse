import Link from 'next/link';
import {readPredictive} from '../lib/predictive-analytics';
import type {EngineeringRow} from '../lib/data-engineering';
const names:Record<string,string>={mean14:'14-day moving average',mean7:'7-day moving average',zero:'Zero demand',last_operating_day:'Previous operating day',lag7_operating_days:'Seven-operating-day lag',pooled_linear_mean14:'Pooled linear regression',croston:'Croston',sba:'SBA',tsb:'TSB'};
function fmt(v:unknown,k=''){
 if(v==null)return 'Not available';
 if(v instanceof Date)return v.toISOString().slice(0,10);
 if(k==='model')return names[String(v)]??String(v);
 if(typeof v==='number'||(typeof v==='string'&&/^-?\d+(\.\d+)?$/.test(v))){
 const n=Number(v);if(!Number.isFinite(n))return 'Not available';
 if(k.endsWith('_pct'))return n.toFixed(2)+'%';
 if(k.includes('value')||k==='minimum_order_usd')return n.toLocaleString('en-US',{style:'currency',currency:'USD'});
 return n.toLocaleString('en-US',{maximumFractionDigits:4});
 }return String(v);
}
function Table({title,rows,fields}:{title:string;rows:EngineeringRow[];fields:string[]}){
 return <section className="panel"><h2>{title}</h2>{rows.length?<div className="table-scroll"><table><thead><tr>{fields.map(f=><th key={f}>{f.replaceAll('_',' ')}</th>)}</tr></thead><tbody>{rows.map((r,i)=><tr key={i}>{fields.map(f=><td key={f}>{fmt(r[f],f)}</td>)}</tr>)}</tbody></table></div>:<p>No records available. Check source and analytical checkpoints.</p>}</section>
}
export async function PredictiveAnalytics(){
 const d=await readPredictive().catch(()=>null);
 const s=d?.summary[0],max=d?Math.max(1,...d.demand.flatMap(r=>[Number(r.actual_units),Number(r.forecast_units)])):1;
 return <main style={{maxWidth:1200,margin:'auto',padding:24}}><header><div><div className="eyebrow">GHOST / PREDICTIVE ANALYTICS</div><h1>Demand & Replenishment Intelligence</h1><p>Explore forecasting accuracy, closing-stock risk and advisory purchasing scenarios.</p></div><Link href="/command-center">Command Center</Link></header>
 <nav style={{display:'flex',gap:16,flexWrap:'wrap',margin:'16px 0'}}><Link href="/data-engineering">Data Engineering</Link><a href="#forecast">Forecast evaluation</a><a href="#risk">Stockout risk</a><a href="#replenishment">Replenishment</a></nav>
 <p className="muted">Synthetic December 2025 history · isolated laboratory · read-only · no automatic purchase orders.</p>
 {!d?<section className="panel" role="alert"><h2>Predictive reporting unavailable</h2><p>No results have been assumed.</p></section>:<>
 <section id="forecast" className="panel"><h2>Forecast evaluation</h2><p>Fixed exploratory holdout: December 24–30, 2025, six operating days, 15,000 SKU-day observations per model. Rolling one-operating-day-ahead predictions. The 14-day moving average is the provisional replenishment policy, not a validated optimal model. Linear regression has lower RMSE but higher aggregate bias. A fresh holdout is needed.</p>
 <div role="img" aria-label="Actual and moving average forecast daily demand">{d.demand.map(r=><div key={fmt(r.date_key)} style={{margin:'10px 0'}}><strong>{fmt(r.date_key)}</strong><div style={{height:18,width:(100*Number(r.actual_units)/max)+'%',background:'#4389df',minWidth:1}}/><small>Actual {fmt(r.actual_units)} units</small><div style={{height:18,width:(100*Number(r.forecast_units)/max)+'%',background:'#94a3b8',minWidth:1}}/><small>Forecast {fmt(r.forecast_units)} units</small></div>)}</div></section>
 <Table title="Model accuracy comparison" rows={d.models} fields={['model','observations','actual_units','forecast_units','mae','rmse','wape_pct','bias_pct']}/>
 <div id="risk"><Table title="Observed closing-stock risk by band" rows={d.risk} fields={['risk_band','observations','zero_close','zero_close_pct']}/><p>Already-empty observations are persistence, not new stockouts. These are rule-based historical rates, not calibrated probabilities.</p></div>
 <section id="replenishment" className="panel"><h2>Advisory replenishment scenario</h2><p>As of {s?fmt(s.as_of):'unavailable'}. Supplier calendar lead times converted to operating days; trailing 14 operating days of demand; assumed 95% cycle service level. Overdue purchase orders are excluded from timely supply but included in total inventory position. Purchase quantities do not guarantee availability.</p>
 {s?<div className="metrics">{[['Products','products'],['Reorder SKUs','reorder_skus'],['Lead-time risk SKUs','lead_risk_skus'],['On-hand units','on_hand'],['Outstanding units','outstanding_units'],['Overdue units','overdue_units'],['Backlog units','backlog_units'],['Unfulfilled order value (not lost revenue)','backlog_order_value'],['Proposed units','proposed_units'],['Proposed procurement value','proposed_purchase_value']].map(([label,k])=><article className="metric" key={k}><span>{label}</span><strong>{fmt(s[k],k)}</strong></article>)}</div>:<p>Recommendations unavailable: checkpoint alignment or source coverage requires review.</p>}</section>
 <Table title="Replenishment priorities" rows={d.priorities} fields={['priority','products','proposed_units','proposed_value']}/>
 <Table title="Supplier purchasing scenarios" rows={d.suppliers} fields={['supplier_code','candidate_skus','proposed_units','proposed_value','minimum_order_usd','minimum_order_status']}/>
 <Table title="SKU recommendations — up to 250, highest proposed value first" rows={d.recommendations} fields={['sku','product_name','supplier_code','priority','calendar_lead_days','lead_operating_days','on_hand','backlog_units','outstanding_units','overdue_units','inbound_within_lead','inventory_position','safety_stock','existing_reorder_point','proposed_reorder_point','modeled_lead_shortfall','proposed_order_units','proposed_purchase_value']}/>
 </>}<footer>Ghost Warehouse · Fictional warehouse · Not affiliated with BMW</footer></main>
}
