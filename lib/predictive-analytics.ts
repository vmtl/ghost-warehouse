import 'server-only';
import {getAnalyticsPool,type EngineeringRow} from './data-engineering';
const queries={
 models:'SELECT * FROM analytics.predictive_model_metrics ORDER BY rmse,model',
 risk:'SELECT * FROM analytics.predictive_risk_metrics ORDER BY zero_close_pct DESC',
 demand:'SELECT * FROM analytics.predictive_demand_daily ORDER BY date_key',
 summary:'SELECT * FROM analytics.replenishment_summary',
 priorities:'SELECT * FROM analytics.predictive_priority_summary ORDER BY products DESC',
 suppliers:'SELECT * FROM analytics.replenishment_supplier_summary ORDER BY proposed_value DESC,supplier_code',
 recommendations:'SELECT sku,product_name,supplier_code,calendar_lead_days,lead_operating_days,on_hand,backlog_units,outstanding_units,overdue_units,inbound_within_lead,safety_stock,existing_reorder_point,proposed_reorder_point,inventory_position,modeled_lead_shortfall,proposed_order_units,proposed_purchase_value,priority FROM analytics.replenishment_recommendations WHERE proposed_order_units>0 OR modeled_lead_shortfall>0 ORDER BY proposed_purchase_value DESC,sku LIMIT 250'
} as const;
export async function readPredictive(){
 const c=await getAnalyticsPool().connect();
 try{await c.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
 const result={} as Record<keyof typeof queries,EngineeringRow[]>;
 for(const key of Object.keys(queries) as (keyof typeof queries)[])result[key]=(await c.query<EngineeringRow>(queries[key])).rows;
 if(result.models.length!==9||result.models.some(r=>Number(r.observations)!==15000)||result.risk.reduce((s,r)=>s+Number(r.observations),0)!==15000||result.demand.length!==6)throw new Error('Incomplete holdout evaluation');
 await c.query('COMMIT');return result;
 }catch(e){await c.query('ROLLBACK').catch(()=>{});throw e;}finally{c.release();}
}
