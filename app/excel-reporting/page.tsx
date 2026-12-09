import type { Metadata } from 'next';
import { readFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { join } from 'node:path';
import manifest from '../../artifacts/excel/source_manifest.json';

export const dynamic = 'force-static';
export const metadata: Metadata = { title: 'Excel Reporting', description: 'Offline executive operations reporting and management analysis using synthetic Ghost Warehouse evidence.' };

function verifiedWorkbook(): boolean {
  try {
    const bytes = readFileSync(join(process.cwd(), 'artifacts', 'excel', manifest.workbook));
    return bytes.length === manifest.workbook_bytes && createHash('sha256').update(bytes).digest('hex') === manifest.workbook_sha256;
  } catch { return false; }
}

export default function ExcelReporting() {
  const available = verifiedWorkbook();
  return <main style={{maxWidth:1100,margin:'0 auto',padding:'36px clamp(18px,4vw,48px)',color:'#e8edf5'}}>
    <a href="/portfolio">← Engineering &amp; analytics portfolio</a>
    <p style={{color:'#95e6d1',marginTop:28,fontWeight:600}}>OFFLINE REPORTING · MICROSOFT EXCEL</p>
    <h1 style={{fontSize:'clamp(32px,5vw,54px)',lineHeight:1.15}}>Executive Operations Intelligence</h1>
    <p style={{maxWidth:760,color:'#bbc9dc',fontSize:18}}>A standalone management reporting workbook that connects archived fulfillment evidence to interactive policy comparisons, performance targets and financial what-if analysis.</p>
    <p className="muted">Version {manifest.version} · Export {manifest.export_date} · Observations 2025-12-01 to 2026-01-30 · Desktop Excel tested · Macro-free</p>
    <div style={{display:'grid',gridTemplateColumns:'repeat(auto-fit,minmax(min(100%,190px),1fr))',gap:14,margin:'24px 0'}}>
      {['24 worksheets','12 charts','383 source records','4 policy alternatives'].map(item=><div className="panel" key={item} style={{margin:0}}><strong>{item}</strong></div>)}
    </div>
    <section className="panel">
      <h2>Download the workbook</h2>
      <p>{available?'The integrity-verified workbook is available as an offline .xlsx file.':'Publication pending: the exact workbook must be uploaded and match its integrity manifest before downloading is enabled.'}</p>
      {available&&<p><a href="/excel-reporting/download" download={manifest.workbook}>Download Excel workbook (.xlsx)</a></p>}
      <p>No database credentials, macros or internet connection are required to use the exported data. All results are synthetic.</p>
      <p><a href="https://github.com/vmtl/ghost-warehouse/tree/main/artifacts/excel">Documentation and version history</a></p>
    </section>
    <section className="panel"><h2>What you can investigate</h2>
      <div style={{display:'grid',gridTemplateColumns:'repeat(auto-fit,minmax(min(100%,235px),1fr))',gap:20}}>
        {[
          ['Executive dashboard','Select a policy and compare throughput, backlog and modeled income.'],
          ['Daily trends','Explore operating-day financial and inventory records.'],
          ['Operational planning','Estimate backlog recovery under adjustable demand and shipment capacity.'],
          ['Statistical and period analysis','Review variability, exception priorities and selected operating periods.'],
          ['Pivot and analyst exploration','Explore a native PivotTable with Scenario slicer and dynamic exception reporting.'],
          ['Daily diagnostics','Identify days missing illustrative targets, negative modeled income and successive backlog changes.'],
          ['Management scorecard','Adjust illustrative targets and inspect favorable or unfavorable variances.'],
          ['Financial what-if','Change revenue, operating costs and fixed expenses; explore a 25-case sensitivity matrix.']
        ].map(([title,detail])=><article key={title}><h3>{title}</h3><p>{detail}</p></article>)}
      </div>
    </section>
    <section className="panel"><h2>Evidence and limitations</h2><p>Five pinned Ghost Warehouse BI extracts supply the embedded records. Policy arms are alternatives, not additive segments. Closing inventory and backlog are snapshots; procurement commitments are not cash expenses. Financial outcomes are modeled, not realized profit. Pivot Analysis remains unprotected to support exploration; 23 other sheets use password-free protection.</p><p><a href="https://github.com/vmtl/ghost-warehouse-bi/tree/0ebd319fb56546ef29b57318d71f83222664e540/data/public/v1">Pinned source extracts</a></p></section>
  </main>;
}
