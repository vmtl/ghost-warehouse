'use client';
import {useState} from 'react';
import WorkspaceNav from '../workspace-nav';
import snapshot from '../portfolio/experiment-snapshot.json';
import {aggregate,comparison,throughput,csvRows,selectDays,metrics} from './model';
import type {Day,Metric} from './model';
import styles from './archive.module.css';
const scenarios={
receiving:{a:snapshot.receiving.control,b:snapshot.receiving.optimized,left:'Control',right:'Optimized',source:snapshot.receiving.source,decision:'Optimized receiving improved shipments and reduced closing backlog across the complete experiment.'},
replenishment:{a:snapshot.replenishment.static,b:snapshot.replenishment.predictive,left:'Static',right:'Predictive',source:snapshot.replenishment.source,decision:'Static replenishment was retained after the complete predictive experiment performed worse.'}};
type Scenario=keyof typeof scenarios;
const number=new Intl.NumberFormat('en-US',{maximumFractionDigits:0});
const money=new Intl.NumberFormat('en-US',{style:'currency',currency:'USD',maximumFractionDigits:0});
const colors=['#a5b7d1','#54d6bd'];
const display=(v:number|null,k:Metric)=>v===null?'—':(metrics.find(m=>m.key===k)?.money?money:number).format(v);
const pct=(v:number|null)=>v===null?'—':(v>0?'+':'')+v.toFixed(2)+'%';
const label=(key:Metric,daily=false)=>key==='deferred'&&daily?'Daily receiving deferrals':metrics.find(m=>m.key===key)?.label;
function Trend({a,b,metric,left,right}:{a:Day[];b:Day[];metric:Metric;left:string;right:string}){
if(!a.length)return <p>No operating days match the selected range.</p>;
const low=Math.min(0,...a.map(d=>d[metric]),...b.map(d=>d[metric])),high=Math.max(1,...a.map(d=>d[metric]),...b.map(d=>d[metric]));
const x=(i:number)=>90+650*i/Math.max(1,a.length-1),y=(v:number)=>205-170*(v-low)/(high-low);
return <figure className={styles.figure}><figcaption>{label(metric,true)} by operating day</figcaption><div className={styles.legend}>{[left,right].map((t,i)=><span key={t}><i style={{background:colors[i]}}/>{t}</span>)}</div><svg viewBox="0 0 770 244" role="img" aria-label={'Daily '+label(metric,true)+' comparison for '+left+' and '+right}>
{[0,.25,.5,.75,1].map(f=>{const v=low+(high-low)*f;return <g key={f}><line x1="90" x2="740" y1={y(v)} y2={y(v)} stroke="#34445a" strokeDasharray="4 5"/><text x="83" y={y(v)+4} textAnchor="end">{display(v,metric)}</text></g>})}
{[a,b].map((rows,j)=><g key={j}><polyline points={rows.map((d,i)=>x(i)+','+y(d[metric])).join(' ')} fill="none" stroke={colors[j]} strokeWidth="3"/>{rows.map((d,i)=><circle key={d.date} cx={x(i)} cy={y(d[metric])} r="3" fill={colors[j]}><title>{d.date+': '+display(d[metric],metric)}</title></circle>)}</g>)}
{a.map((d,i)=>(i===0||i===a.length-1||i%Math.max(1,Math.ceil(a.length/5))===0)&&<text key={d.date} x={x(i)} y="230" textAnchor="middle">{d.date.slice(5)}</text>)}</svg></figure>;
}
export default function ArchiveDashboard(){
const [scenario,setScenario]=useState<Scenario>('receiving');
const s=scenarios[scenario],first=s.a[0].date,last=s.a[s.a.length-1].date;
const [from,setFrom]=useState(first),[to,setTo]=useState(last),[metric,setMetric]=useState<Metric>('backlog'),[chosen,setChosen]=useState('');
const valid=!!from&&!!to&&from>=first&&to<=last&&from<=to;
const a=valid?selectDays(s.a,from,to):[],b=valid?selectDays(s.b,from,to):[];
const selected=a.find(d=>d.date===chosen)??a[a.length-1],peer=b.find(d=>d.date===selected?.date);
function changeScenario(key:Scenario){const n=scenarios[key];setScenario(key);setFrom(n.a[0].date);setTo(n.a[n.a.length-1].date);setChosen('');}
function preset(n:number){setFrom(s.a[Math.max(0,s.a.length-n)].date);setTo(last);setChosen('');}
function download(){const url=URL.createObjectURL(new Blob([csvRows(a,b,s.left,s.right)],{type:'text/csv;charset=utf-8'}));const link=document.createElement('a');link.href=url;link.download='ghost-warehouse-'+scenario+'-'+from+'-'+to+'.csv';document.body.appendChild(link);link.click();link.remove();setTimeout(()=>URL.revokeObjectURL(url),1000);}
return <main className={styles.dashboard}><WorkspaceNav active="operations"/>
<div className={styles.top}><a href="/">Portfolio home</a><span>ARCHIVED / NO DATABASE CONNECTION</span></div>
<div className={styles.hero}><div className={styles.kicker}>GHOST WAREHOUSE · OPERATIONS INTELLIGENCE</div><h1>Historical operations dashboard</h1><p>Explore original simulated operating days, compare policies, inspect daily records and export evidence. Calculations run locally in the browser from archived JSON.</p></div>
<section className={styles.panel} aria-label="Dashboard filters"><div className={styles.filters}>
<label>Experiment<select value={scenario} onChange={e=>changeScenario(e.target.value as Scenario)}><option value="receiving">Receiving and storage · Dec 2025</option><option value="replenishment">Replenishment · Dec 2025–Jan 2026</option></select></label>
<label>From<input type="date" min={first} max={last} value={from} onChange={e=>{setFrom(e.target.value);setChosen('');}}/></label><label>Through<input type="date" min={first} max={last} value={to} onChange={e=>{setTo(e.target.value);setChosen('');}}/></label></div>
<div className={styles.actions}><button onClick={()=>preset(s.a.length)}>Full experiment</button><button onClick={()=>preset(14)}>Last 14 operating days</button><button onClick={()=>preset(7)}>Last 7 operating days</button><button className={styles.primary} disabled={!a.length} onClick={download}>Export selected CSV</button></div>
<p className={styles.note} aria-live="polite">{valid?a.length+' matched operating days · '+s.left+' vs '+s.right:'Select a valid date range within '+first+' to '+last+'.'}</p></section>
<div className={styles.cards}>{(['orders','shipped','received','backlog','revenue','income'] as Metric[]).map(key=><article className={styles.card} key={key}><span>{label(key)}</span><strong>{display(aggregate(b,key),key)}</strong><div>{s.right} · {s.left}: {display(aggregate(a,key),key)}</div><small>{pct(comparison(aggregate(a,key),aggregate(b,key)))} relative change</small></article>)}</div>
<section className={styles.panel}><h2>Shipment-to-demand ratio</h2><div className={styles.pair}>{[[s.left,a],[s.right,b]].map(([name,rows])=><div key={name as string}><small>{name as string}</small><strong>{throughput(rows as Day[])===null?'—':throughput(rows as Day[])!.toFixed(2)+'%'}</strong></div>)}</div><p className={styles.note}>Shipped orders divided by new orders, not cohort fulfillment or service level.</p></section>
<section className={styles.panel}><div className={styles.charthead}><h2>Historical trend</h2><label>Metric<select value={metric} onChange={e=>setMetric(e.target.value as Metric)}>{metrics.map(m=><option key={m.key} value={m.key}>{label(m.key,true)}</option>)}</select></label></div><Trend a={a} b={b} metric={metric} left={s.left} right={s.right}/></section>
<section className={styles.panel}><h2>Period comparison</h2><div className="table-scroll"><table><thead><tr><th scope="col">Metric</th><th scope="col">{s.left}</th><th scope="col">{s.right}</th><th scope="col">Change</th></tr></thead><tbody>{metrics.map(m=><tr key={m.key}><th scope="row">{m.label}</th><td>{display(aggregate(a,m.key),m.key)}</td><td>{display(aggregate(b,m.key),m.key)}</td><td>{pct(comparison(aggregate(a,m.key),aggregate(b,m.key)))}</td></tr>)}</tbody></table></div><p className={styles.note}>Period flows are summed. Closing backlog is the last selected day's snapshot, not a sum. Relative change is unavailable for nonpositive baselines. Receiving deferrals may count repeated units; procurement commitments are not cash expenditure.</p></section>
<div className={styles.two}><section className={styles.panel}><h2>Daily operating records</h2><p className={styles.note}>Select any date to inspect its metrics.</p><div className={styles.scroll}><table><thead><tr><th>Date</th><th>Orders</th><th>{s.left} shipped</th><th>{s.right} shipped</th></tr></thead><tbody>{a.map((d,i)=><tr key={d.date}><td><button className={selected?.date===d.date?styles.active:styles.datebutton} onClick={()=>setChosen(d.date)} aria-pressed={selected?.date===d.date}>{d.date}</button></td><td>{number.format(d.orders)}</td><td>{number.format(d.shipped)}</td><td>{display(b[i]?.shipped??null,'shipped')}</td></tr>)}</tbody></table></div></section>
<section className={styles.panel}><h2>Daily drill-down</h2><p className={styles.note}>{selected?.date??'No selected date'}</p><div className="table-scroll"><table><thead><tr><th>Metric</th><th>{s.left}</th><th>{s.right}</th></tr></thead><tbody>{metrics.map(m=><tr key={m.key}><th scope="row">{label(m.key,true)}</th><td>{display(selected?.[m.key]??null,m.key)}</td><td>{display(peer?.[m.key]??null,m.key)}</td></tr>)}</tbody></table></div></section></div>
<section className={styles.panel}><h2>Decision and provenance</h2><p>{s.decision} This is the conclusion of the complete experiment, not a recommendation inferred from the selected range.</p><p>Records cover {first} through {last}. Two matched policy arms, {s.a.length} operating days each. All data is synthetic. Product-level inventory, physical counts and individual order records are not included in this daily snapshot.</p><a href={s.source}>Inspect original evidence</a> · <a href="https://github.com/vmtl/ghost-warehouse/tree/main/app/archived-operations">Dashboard source code</a></section>
<footer>Independent warehouse simulation · Archived daily aggregates · No proprietary employer data.</footer></main>;
}
