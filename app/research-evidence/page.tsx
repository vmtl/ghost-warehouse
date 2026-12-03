import Link from 'next/link';
export default function ResearchEvidence(){
 const root='https://github.com/vmtl/ghost-warehouse/blob/main/docs/evidence/';
 return <main style={{maxWidth:1100,margin:'auto',padding:24}}><header><div><div className="eyebrow">GHOST / RESEARCH</div><h1>Research Evidence Archive</h1><p>Completed experiments, reproducibility and performance evidence. Synthetic scenarios, not real warehouse operations.</p></div><Link href="/command-center">Command Center</Link></header>
 <section className="panel"><h2>Receiving optimization</h2><p>Matched 26-day control and optimized replay, including storage and reconciliation evidence.</p><Link href="/experiment-comparison">Open comparison</Link> · <Link href="/pipeline-monitoring">Checkpoint archive</Link></section>
 <section className="panel"><h2>Predictive replenishment</h2><p>27 matched operating days. Static led overall; predictive improved in the final six operating days. Procurement commitments are not cash expenses.</p><a href={root+'predictive-replenishment-2026-01-30.json'}>Open verified experiment evidence</a></section>
 <section className="panel"><h2>Deterministic replay</h2><p>12 matching normalized entity fingerprints across independent one-day simulations. Inbound receipts were not exercised.</p><a href={root+'deterministic-replay-2025-12-01.json'}>Open reproducibility evidence</a></section>
 <section className="panel"><h2>SQL performance</h2><p>Covering index and batched order-line retrieval preserved all 17,135 pending order lines. Results measure SQL execution, not full replay throughput.</p><a href={root+'annual-order-line-performance-2025-12-30.json'}>Open benchmark evidence</a></section>
 <section className="panel"><h2>ICQA integration</h2><p>Archived December 1, 2025 test, with 25 planned assignments and no physical count observations.</p><Link href="/icqa">Open ICQA evidence</Link></section>
 <p className="muted">Evidence archives preserve measured results and provenance; they are not restorable database backups.</p></main>;
}
