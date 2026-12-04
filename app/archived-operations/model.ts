export type Day={date:string;orders:number;shipped:number;shippedUnits:number;received:number;deferred:number;backlog:number;purchase:number;revenue:number;income:number};
export type Metric=Exclude<keyof Day,'date'>;
export const metrics:{key:Metric;label:string;money?:boolean}[]=[
{key:'orders',label:'New customer orders'},{key:'shipped',label:'Shipped orders'},{key:'shippedUnits',label:'Shipped units'},{key:'received',label:'Received units'},{key:'deferred',label:'Cumulative receiving deferrals'},{key:'backlog',label:'Closing order backlog'},{key:'purchase',label:'Procurement commitments',money:true},{key:'revenue',label:'Modeled shipment revenue',money:true},{key:'income',label:'Modeled operating income',money:true}];
export function selectDays(rows:Day[],from:string,to:string):Day[]{return !from||!to||from>to?[]:rows.filter(d=>d.date>=from&&d.date<=to);}
export function aggregate(rows:Day[],key:Metric):number|null {return !rows.length?null:key==='backlog'?rows[rows.length-1].backlog:rows.reduce((sum,d)=>sum+d[key],0);}
export function comparison(a:number|null,b:number|null):number|null {return a===null||b===null||a<=0?null:(b-a)/a*100;}
export function throughput(rows:Day[]):number|null {const a=aggregate(rows,'orders'),b=aggregate(rows,'shipped');return a&&b!==null?100*b/a:null;}
export function csvRows(a:Day[],b:Day[],left:string,right:string):string {
const keys=metrics.map(m=>m.key);const rows=[['scenario','operating_date',...keys].join(',')];
for(const [label,days] of [[left,a],[right,b]] as [string,Day[]][]){for(const d of days)rows.push(['"'+label.replaceAll('"','""')+'"',d.date,...keys.map(k=>String(d[k]))].join(','));}
return rows.join('\r\n')+'\r\n';
}
