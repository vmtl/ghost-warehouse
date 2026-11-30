import {getPool} from '../lib/reporting';
import type {ReactNode} from 'react';
const money=(v:unknown)=>v==null?'—':Number(v).toLocaleString('en-US',{style:'currency',currency:'USD'});
const num=(v:unknown)=>Number(v??0);
function Table({headers,rows}:{headers:string[],rows:ReactNode[][]}){return <div className="table-scroll"><table><thead><tr>{headers.map(h=><th key={h}>{h}</th>)}</tr></thead><tbody>{rows.map((r,i)=><tr key={i}>{r.map((v,j)=><td key={j}>{v}</td>)}</tr>)}</tbody></table></div>}
export async function Financial(){try{
const c=await getPool().connect();
let data;
try{await c.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
const totals=(await c.query('SELECT count(*) days,sum(revenue) revenue,sum(cogs) cogs,sum(gross_profit) gross_profit,sum(labor_cost) labor,sum(packaging_cost) packaging,sum(freight_cost) freight,sum(facility_cost) facility,sum(modeled_operating_income) income FROM reporting.financial_pnl_daily')).rows[0];
const daily=(await c.query('SELECT operating_date::text,revenue,gross_profit,modeled_operating_income FROM reporting.financial_pnl_daily ORDER BY operating_date DESC LIMIT 30')).rows;
const categories=(await c.query('SELECT * FROM reporting.financial_category ORDER BY shipment_revenue DESC')).rows;
const products=(await c.query('SELECT * FROM reporting.financial_product ORDER BY estimated_gross_profit DESC,sku LIMIT 100')).rows;
const forecast=(await c.query('SELECT * FROM reporting.financial_forecast ORDER BY horizon_days,scenario')).rows;
const carrying=(await c.query('SELECT * FROM reporting.financial_carrying_cost')).rows[0];
await c.query('COMMIT');data={totals,daily,categories,products,forecast,carrying};
}catch(e){await c.query('ROLLBACK').catch(()=>{});throw e;}finally{c.release();}
const {totals:t,daily,categories,products,forecast,carrying}=data;
return <><p className="muted">Simulated USD financial intelligence. Completed-day P&amp;L excludes pilot shipments; category and SKU totals include all recorded shipments. Current catalog costs estimate COGS, not historical accounting costs.</p><div className="metrics">{[['Shipment revenue',t.revenue],['Estimated gross profit',t.gross_profit],['Modeled operating income',t.income],['Current inventory valuation',carrying?.inventory_value]].map(([label,value])=><article className="metric" key={label}><span>{label}</span><strong>{money(value)}</strong></article>)}</div>
<section className="panel"><h2>Modeled profit and loss</h2><p>{t.days} completed operating days · Operating margin {num(t.revenue)>0?(100*num(t.income)/num(t.revenue)).toFixed(2)+'%':'—'}</p><Table headers={['Metric','USD']} rows={ [['Revenue',t.revenue],['COGS',t.cogs],['Gross profit',t.gross_profit],['Labor and payroll burden',t.labor],['Packaging',t.packaging],['Freight',t.freight],['Facility',t.facility],['Operating income',t.income]].map(([k,v])=>[k,money(v)])}/><p className="muted">Scheduled wages and illustrative expenses; excludes taxes, depreciation and actual attendance. Annualized inventory carrying cost {money(carrying?.annualized_carrying_cost)} is separate.</p></section>
<section className="panel"><h2>Daily financial history</h2><Table headers={['Date','Revenue','Gross profit','Operating income']} rows={daily.map(r=>[r.operating_date,money(r.revenue),money(r.gross_profit),money(r.modeled_operating_income)])}/></section>
<section className="panel"><h2>Financial scenario projections</h2><p className="muted">Provisional below 14 completed operating days. Volume scenarios ±20%; no inventory or capacity constraints.</p><Table headers={['Scenario','Operating days','Training days','Revenue','Operating income','History status']} rows={forecast.map(r=>[r.scenario,r.horizon_days,r.training_days,money(r.projected_revenue),money(r.projected_operating_income),r.sufficient_history?'Threshold met':'Provisional'])}/></section>
<section className="panel"><h2>Category profitability</h2><Table headers={['Category','Revenue','Gross profit','Margin','Backlog value','Inventory value']} rows={categories.map(r=>[r.category,money(r.shipment_revenue),money(r.estimated_gross_profit),r.gross_margin_pct==null?'—':num(r.gross_margin_pct).toFixed(2)+'%',money(r.backlog_sales_value),money(r.inventory_value)])}/></section>
<section className="panel"><h2>Top 100 SKUs by estimated gross profit</h2><Table headers={['SKU','Product','Revenue','Gross profit','Inventory value']} rows={products.map(r=>[r.sku,r.product_name,money(r.shipment_revenue),money(r.estimated_gross_profit),money(r.inventory_value)])}/></section></>;
}catch{console.error('Financial reporting unavailable');return <section className="panel"><h2>Financial reporting unavailable</h2><p>Live financial metrics could not be loaded. No fallback values are displayed.</p></section>}}
