import type { Metadata } from 'next';
import snapshot from './experiment-snapshot.json';

export const dynamic = 'force-static';
export const metadata: Metadata = {
  title: 'Engineering & Analytics Portfolio',
  description: 'Explore reproducible warehouse analytics, data engineering and controlled simulation experiments without a live database connection.',
};

const repo = 'https://github.com/vmtl/ghost-warehouse';
const dimensional = repo + '/blob/8f3513eb8aa8416b70b1d52693265b75866a720c/';
const replay = repo + '/blob/1220fc86e5aeeedde4b06929180768be730f3b3c/';
type Day = typeof snapshot.receiving.control[number];
const fmt = new Intl.NumberFormat('en-US', {maximumFractionDigits: 0});
const usd = new Intl.NumberFormat('en-US', {style:'currency',currency:'USD',maximumFractionDigits:0});
const total = (rows: Day[], key: Exclude<keyof Day,'date'>) => rows.reduce((sum,row)=>sum+row[key],0);
const pct = (a:number,b:number) => a===0?'—':((b-a)/a*100>0?'+':'')+((b-a)/a*100).toFixed(2)+'%';
const r = snapshot.receiving;
const p = snapshot.replenishment;

function Comparison({rows,left,right,currency=false}:{rows:{label:string;a:number;b:number;currency?:boolean}[];left:string;right:string;currency?:boolean}) {
  return <div className="table-scroll"><table><thead><tr><th scope="col">Metric</th><th scope="col">{left}</th><th scope="col">{right}</th><th scope="col">Change</th></tr></thead><tbody>
    {rows.map(row=>{const f=row.currency||currency?usd:fmt;return <tr key={row.label}><th scope="row">{row.label}</th><td>{f.format(row.a)}</td><td>{f.format(row.b)}</td><td>{pct(row.a,row.b)}</td></tr>})}
  </tbody></table></div>;
}
function BacklogChart({a,b,labels}:{a:Day[];b:Day[];labels:[string,string]}) {
  const max=Math.max(1,...a.map(d=>d.backlog),...b.map(d=>d.backlog));
  const x=(i:number)=>52+i*632/Math.max(1,a.length-1);
  const y=(n:number)=>196-n/max*166;
  const line=(rows:Day[])=>rows.map((d,i)=>x(i)+','+y(d.backlog)).join(' ');
  return <figure className="gw-chart"><figcaption>Closing order backlog by operating day</figcaption><div className="legend"><span><i style={{background:'#a3b4cb'}}/>{labels[0]}</span><span><i style={{background:'#5ee0c1'}}/>{labels[1]}</span></div>
    <div className="archive-chart-scroll" role="region" aria-label="Scrollable backlog chart" tabIndex={0}><svg viewBox="0 0 710 232" role="img" aria-label={'Closing backlog: '+labels[0]+' '+fmt.format(a[a.length-1].backlog)+'; '+labels[1]+' '+fmt.format(b[b.length-1].backlog)+' orders at period end.'} className="chart">
      {[0,.25,.5,.75,1].map(v=><g key={v}><line x1="52" x2="684" y1={y(max*v)} y2={y(max*v)} stroke="#334155" strokeDasharray="4 5"/><text x="45" y={y(max*v)+3} textAnchor="end">{fmt.format(max*v)}</text></g>)}
      <polyline points={line(a)} fill="none" stroke="#a3b4cb" strokeWidth="3" strokeLinejoin="round"/>
      <polyline points={line(b)} fill="none" stroke="#5ee0c1" strokeWidth="3" strokeLinejoin="round"/>
      {a.map((d,i)=>(i===0||i===a.length-1||i%7===0)&&<text key={d.date} x={x(i)} y="218" textAnchor="middle">{d.date.slice(5)}</text>)}
    </svg></div><p className="muted">Synthetic daily records. See the source archive for the complete observations.</p></figure>;
}
const skills=[
  {title:'SQL & relational modeling',text:'Operational schema, constraints, inventory ledger, aggregation, reporting views and reconciliation.',url:repo+'/tree/main/sql'},
  {title:'Python & automation',text:'Deterministic data generation, transactional simulation, testing and orchestration.',url:repo+'/tree/1220fc86e5aeeedde4b06929180768be730f3b3c/scripts'},
  {title:'Dimensional modeling & ETL',text:'Fact and dimension tables, SCD Types 1 and 2, incremental loads, watermarks and lineage.',url:dimensional+'sql/025_dimensional_warehouse.sql'},
  {title:'BI & business analytics',text:'Operational KPIs, warehouse capacity, fulfillment, procurement, financial modeling and controlled experiments.',url:repo+'/tree/main/docs'},
  {title:'Data quality & governance',text:'Inventory reconciliation, deterministic replay, audit checks and release controls.',url:dimensional+'sql/027_dimensional_validation.sql'},
  {title:'Forecasting & decision science',text:'Intermittent demand baselines, stockout-risk heuristics, replenishment evaluation and policy selection.',url:repo+'/tree/db80ab2f6de751e54c69c2ce5b9891a76ec47e24'},
  {title:'Performance engineering',text:'Batch database operations, indexes, fewer round trips and accelerated replay validation.',url:replay+'docs/evidence/annual-performance-approved.json'},
  {title:'Deployment & version control',text:'Next.js, TypeScript, Vercel, GitHub Actions and automated regression checks.',url:repo+'/tree/main/.github/workflows'},
];
export default function Portfolio(){
  const shippedA=total(r.control,'shipped'),shippedB=total(r.optimized,'shipped');
  const receivingRows=[
    {label:'Customer orders',a:total(r.control,'orders'),b:total(r.optimized,'orders')},
    {label:'Shipped orders',a:shippedA,b:shippedB},
    {label:'Shipped units',a:total(r.control,'shippedUnits'),b:total(r.optimized,'shippedUnits')},
    {label:'Received units',a:total(r.control,'received'),b:total(r.optimized,'received')},
    {label:'Closing backlog',a:r.control[r.control.length-1].backlog,b:r.optimized[r.optimized.length-1].backlog},
    {label:'Cumulative receiving deferrals',a:total(r.control,'deferred'),b:total(r.optimized,'deferred')},
  ];
  const replenishmentRows=[
    {label:'Customer orders',a:total(p.static,'orders'),b:total(p.predictive,'orders')},
    {label:'Shipped orders',a:total(p.static,'shipped'),b:total(p.predictive,'shipped')},
    {label:'Shipped units',a:total(p.static,'shippedUnits'),b:total(p.predictive,'shippedUnits')},
    {label:'Procurement commitments',a:total(p.static,'purchase'),b:total(p.predictive,'purchase'),currency:true},
    {label:'Modeled revenue',a:total(p.static,'revenue'),b:total(p.predictive,'revenue'),currency:true},
    {label:'Modeled operating income',a:total(p.static,'income'),b:total(p.predictive,'income'),currency:true},
    {label:'Closing backlog',a:p.static[p.static.length-1].backlog,b:p.predictive[p.predictive.length-1].backlog},
  ];
  return <main className="gw-portfolio">
    <style>{`
      .gw-portfolio{max-width:1180px;padding:36px clamp(18px,4vw,48px);color:#e8edf5}
      .gw-portfolio .gw-top{display:flex;flex-wrap:wrap;gap:12px;align-items:center;justify-content:space-between;margin-bottom:40px}
      .gw-portfolio .gw-top strong{letter-spacing:.14em;font-size:13px;color:#a4c7ff}
      .gw-portfolio .gw-pill{border:1px solid #355369;border-radius:30px;padding:6px 12px;color:#95e6d1;font-size:12px}
      .gw-portfolio h1{font-size:clamp(34px,5vw,58px);line-height:1.12;max-width:18ch;margin:12px 0 20px}
      .gw-portfolio .gw-lead{font-size:clamp(16px,2vw,20px);max-width:72ch;color:#bbc9dc}
      .gw-portfolio .gw-actions{display:flex;flex-wrap:wrap;gap:12px;margin:24px 0}
      .gw-portfolio .gw-actions a{padding:10px 15px;border:1px solid #476488;border-radius:7px;font-weight:600}
      .gw-portfolio .gw-actions a:first-child{background:#2860a9;color:white}
      .gw-portfolio .gw-disclaimer{padding:12px 16px;border-left:3px solid #7893b5;background:#151f2d;color:#b7c5d7}
      .gw-portfolio .gw-metrics{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:12px;margin:30px 0 46px}
      .gw-portfolio .gw-metrics .metric strong{font-size:28px}
      .gw-portfolio .gw-section{margin:42px 0;scroll-margin-top:20px}
      .gw-portfolio h2{font-size:26px;margin:0 0 12px;line-height:1.25}
      .gw-portfolio h3{font-size:17px;margin:0 0 8px}
      .gw-portfolio .gw-grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,245px),1fr));gap:14px}
      .gw-portfolio .gw-grid .panel{margin:0}
      .gw-portfolio .gw-grid p{color:#b5c4d8}
      .gw-portfolio .gw-chart{margin:22px 0 0}
      .gw-portfolio .gw-chart figcaption{font-weight:bold;margin-bottom:8px}
      .gw-portfolio .gw-flow{display:grid;grid-template-columns:repeat(auto-fit,minmax(135px,1fr));gap:10px;margin:20px 0}
      .gw-portfolio .gw-flow div{border-left:3px solid #83b7ff;background:#172536;padding:12px}
      .gw-portfolio .gw-flow small{display:block;color:#a8b9cc}
      .gw-portfolio .gw-source{display:flex;flex-wrap:wrap;gap:14px;margin-top:18px}
      .gw-portfolio .gw-kicker{color:#a7b9d0;font-size:12px;font-weight:bold;letter-spacing:.12em;text-transform:uppercase}
      @media(max-width:520px){.gw-portfolio .gw-actions a{width:100%;text-align:center;min-height:44px}.gw-portfolio .gw-metrics{grid-template-columns:repeat(2,minmax(0,1fr))}}@media(max-width:360px){.gw-portfolio .gw-metrics{grid-template-columns:minmax(0,1fr)}}
      .gw-portfolio .gw-footer{border-top:1px solid #334155;padding-top:18px}
    `}</style>
    <div className="gw-top"><strong>GHOST WAREHOUSE</strong><span className="gw-pill">Archived evidence · No live database required</span></div>
    <div className="gw-kicker">Data engineering / business intelligence / operations analytics</div>
    <h1>Warehouse operations, engineered into insight.</h1>
    <p className="gw-lead">An end-to-end portfolio platform for a fictional automotive performance-parts warehouse. Explore the operational data model, analytical engineering, controlled experiments and decisions supported by the resulting evidence.</p>
    <div className="gw-actions"><a href="/command-center">Launch Warehouse Command Center</a><a href="/archived-operations">Interactive dashboard</a><a href="#case-studies">Explore case studies</a><a href="/research-library">Research Evidence Library</a><a href="/data-engineering">Data Engineering Explorer</a><a href={repo}>GitHub repository</a></div>
    <p className="gw-disclaimer">Independent synthetic simulation, not affiliated with BMW. No proprietary employer data or realized company outcomes. This page uses archived evidence and does not connect to Neon.</p>
    <div className="gw-metrics">{[{label:'Product SKUs',value:'2,500'},{label:'Storage locations',value:'8,000'},{label:'Simulated employees',value:'75'},{label:'Shipped orders uplift',value:pct(shippedA,shippedB)},{label:'Dimensional records¹',value:'313,579'}].map(m=><div className="metric" key={m.label}><span>{m.label}</span><strong>{m.value}</strong></div>)}</div>
    <p className="muted">¹ Isolated December analytical development checkpoint; not the current live database size.</p>
    <section id="case-studies" className="gw-section">
      <div className="gw-kicker">01 / Business analytics</div><h2>Receiving and storage optimization</h2>
      <p>December 1–30, 2025 · 26 matched operating days. Compare chronological receiving and fixed orientation against demand-prioritized receiving and orientation-aware placement.</p>
      <div className="panel"><Comparison rows={receivingRows} left="Control" right="Optimized"/><BacklogChart a={r.control} b={r.optimized} labels={['Control','Optimized']}/></div>
      <p><strong>Decision:</strong> The optimized strategy improved shipment throughput and reduced closing backlog. Both arms passed 608 reconciliation checks. The combined interventions were not independently isolated; cumulative deferrals may count the same units on multiple days.</p>
      <div className="gw-source"><a href={r.source}>Archived daily evidence</a><a href={repo+'/tree/5cbe69be215c144978daa1e562d897afb446ac68'}>Experiment implementation</a></div>
    </section>
    <section className="gw-section">
      <div className="gw-kicker">02 / Decision science</div><h2>Predictive replenishment evaluation</h2>
      <p>December 31, 2025–January 30, 2026 · 27 matched operating days. Compare static procurement with demand-driven replenishment.</p>
      <div className="panel"><Comparison rows={replenishmentRows} left="Static" right="Predictive"/><BacklogChart a={p.static} b={p.predictive} labels={['Static','Predictive']}/></div>
      <p><strong>Decision:</strong> Retain the static policy. The predictive policy shipped fewer orders, increased procurement commitments and reduced modeled operating income. Procurement commitments are not cash expenditure. These are synthetic, finite-window results, not a production forecasting guarantee.</p>
      <div className="gw-source"><a href={p.source}>Archived daily evidence</a><a href={repo+'/tree/db80ab2f6de751e54c69c2ce5b9891a76ec47e24'}>Experiment implementation</a></div>
    </section>
    <section id="engineering" className="gw-section">
      <div className="gw-kicker">03 / Data engineering</div><h2>From transactions to analytical models</h2>
      <div className="gw-flow" aria-label="Conceptual data flow"><div><strong>Python</strong><small>Deterministic events</small></div><div><strong>PostgreSQL</strong><small>Operational ledger</small></div><div><strong>SQL</strong><small>Reporting &amp; reconciliation</small></div><div><strong>Dimensional ETL</strong><small>Isolated development</small></div><div><strong>Next.js</strong><small>Dashboards &amp; archive</small></div></div>
      <div className="gw-grid">
        <article className="panel"><h3>Dimensional warehouse</h3><p>Six core dimensions, seven core fact tables, SCD handling, historical inventory snapshots and 26 validation rules. Initial and no-change incremental loads verified; full-year materialization and live new-date refresh remain incomplete.</p><a href={dimensional+'sql/025_dimensional_warehouse.sql'}>Schema SQL</a> · <a href={dimensional+'sql/026_dimensional_load.sql'}>ETL SQL</a></article>
        <article className="panel"><h3>Pipeline reliability</h3><p>Twelve normalized business fingerprints matched in a deterministic replay experiment. A separate accelerated-only validation passed 700 checks and 163 tests without a contemporaneous baseline speed comparison.</p><a href={repo+'/blob/main/docs/evidence/deterministic-replay-2025-12-01.json'}>Replay evidence</a> · <a href={replay+'docs/evidence/annual-performance-approved.json'}>Performance evidence</a></article>
        <article className="panel"><h3>Inventory control &amp; quality assurance</h3><p>25 planned cycle counts in an isolated integration. Physical observations were not fabricated, so no inventory accuracy improvement is claimed.</p><a href={repo+'/blob/main/docs/evidence/icqa-integration-2025-12-01.json'}>ICQA evidence</a></article>
        <article className="panel"><h3>Financial intelligence</h3><p>{usd.format(total(r.optimized,'revenue'))} modeled shipment revenue for the optimized December experiment. Financial reporting connects fulfillment, procurement, labor and modeled costs.</p><a href={repo+'/blob/main/docs/financial-model.md'}>Financial methodology</a></article>
      </div>
    </section>
    <section className="gw-section"><div className="gw-kicker">04 / Technical capabilities</div><h2>Skills demonstrated</h2><div className="gw-grid">{skills.map(s=><article className="panel" key={s.title}><h3>{s.title}</h3><p>{s.text}</p><a href={s.url}>Inspect implementation</a></article>)}</div></section>
    <section className="gw-section"><h2>Explore the operational application</h2><p>The existing warehouse dashboards use PostgreSQL and may be unavailable during database quota exhaustion. This archived portfolio remains accessible independently of those routes.</p><div className="gw-source"><a href="/archived-operations">Archived operations dashboard (no database)</a><a href="/operations">Operations dashboard (requires database)</a><a href={repo}>Review source repository</a></div></section>
    <footer className="gw-footer">Ghost Warehouse · Independent portfolio project · Historical simulation snapshots, not live facility telemetry.</footer>
  </main>;
}
