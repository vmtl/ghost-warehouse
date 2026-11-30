import Link from 'next/link';
import evidence from '../../../data/governance_experiment.json';
export default function Page(){
 return <main style={{maxWidth:960,margin:'auto',padding:'48px 24px',lineHeight:1.65}}>
 <Link href="/case-studies">Back to case studies</Link><p>GHOST WAREHOUSE / CASE STUDY 02</p><h1>Data Pipeline Migration and Governance</h1>
 <p>Inspired by professional operational reporting migration experience at Amazon. The evidence below comes from a synthetic PostgreSQL migration rehearsal, not employer systems.</p>
 <h2>Business problem</h2><p>Changes to upstream relations can silently break downstream reporting or alter business metrics. A release must establish dependency impact, schema compatibility and output integrity before approval.</p>
 <h2>Engineering approach</h2><p>Discover dependencies from PostgreSQL catalogs, freeze expected schema contracts, rehearse changes on an isolated database branch, reconcile business outputs and persist release assessments. Review additive changes explicitly rather than treating them as automatically safe.</p>
 <h2>Dependency impact</h2><ul>{evidence.impact.slice(0,5).map(r=><li key={r.upstream_name}>{r.upstream_schema}.{r.upstream_name}: {r.downstream_views} downstream views, depth {r.max_depth}</li>)}</ul>
 <h2>Release gate evidence</h2>{evidence.assessments.map(r=><section className="panel" key={r.assessment_id}><h3>{r.release_gate}</h3><p>{r.review_columns} columns requiring review; {r.blocking_columns} blocking columns; {r.failed_outputs} failed outputs.</p></section>)}
 <p>The recorded gate moved from HOLD to PASS after review of 19 schema additions. All five selected aggregate output checks passed.</p>
 <h2>Reconciliation</h2><table><thead><tr><th>Metric</th><th>Expected</th><th>Actual</th><th>Status</th></tr></thead><tbody>{evidence.outputs.map(r=><tr key={r.metric}><td>{r.metric}</td><td>{r.expected}</td><td>{r.actual}</td><td>{r.status}</td></tr>)}</tbody></table>
 <h2>Limitations</h2><p>Aggregate checks do not establish row-level equivalence. This is frozen rehearsal evidence, not a production migration or live reliability measurement. The execution telemetry snapshot contains {evidence.executions.length} records; actual workflow ingestion is not connected.</p>
 <h2>Technical competencies</h2><p>PostgreSQL catalog analysis, dependency mapping, schema contracts, release controls, reconciliation and observability design.</p><Link href="/governance">Explore governance evidence dashboard</Link>
 </main>
}