import 'server-only';
import {getPool} from './reporting';
export type Filters=Record<string,string|string[]|undefined>;
export const field=(f:Filters,k:string)=>typeof f[k]==='string'?(f[k] as string).trim().slice(0,100):'';
export async function products(f:Filters){
 const q=field(f,'q'),category=field(f,'category'),brand=field(f,'brand'),stock=field(f,'stock');
 const requested=Number(field(f,'page')); const page=Number.isSafeInteger(requested)?Math.max(1,Math.min(1000,requested)):1;
 const c=await getPool().connect();
 try{
 await c.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
 const where="WHERE ($1='' OR strpos(lower(concat_ws(' ',sku,product_name,brand,category)),lower($1))>0) AND ($2='' OR category=$2) AND ($3='' OR brand=$3) AND ($4='' OR ($4='in' AND units>0) OR ($4='out' AND units<=0))";
 const args=[q,category,brand,stock];
 const count=Number((await c.query('SELECT count(*) AS total FROM reporting.product_catalog '+where,args)).rows[0].total);
 const last=Math.max(1,Math.ceil(count/50)),current=Math.min(page,last);
 const rows=(await c.query('SELECT * FROM reporting.product_catalog '+where+' ORDER BY sku LIMIT 50 OFFSET $5',[...args,(current-1)*50])).rows;
 const categories=(await c.query('SELECT DISTINCT category FROM reporting.product_catalog WHERE category IS NOT NULL ORDER BY category')).rows.map(r=>String(r.category));
 const brands=(await c.query('SELECT DISTINCT brand FROM reporting.product_catalog WHERE brand IS NOT NULL ORDER BY brand')).rows.map(r=>String(r.brand));
 await c.query('COMMIT');return {rows,count,current,last,categories,brands,q,category,brand,stock};
 }catch(e){await c.query('ROLLBACK').catch(()=>{});throw e;}finally{c.release();}
}
export async function warehouse(f:Filters){
 const c=await getPool().connect();
 try{
 await c.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
 const zones=(await c.query('SELECT zone_code,zone_name,count(*) AS locations,count(*) FILTER(WHERE units>0) AS occupied,sum(units) AS units FROM reporting.storage_locations GROUP BY zone_code,zone_name ORDER BY zone_code')).rows;
 const zone=zones.find(z=>z.zone_code===field(f,'zone'))?.zone_code??zones[0]?.zone_code??'';
 const aisles=(await c.query('SELECT aisle,count(*) AS locations,count(*) FILTER(WHERE units>0) AS occupied FROM reporting.storage_locations WHERE zone_code=$1 GROUP BY aisle ORDER BY aisle',[zone])).rows;
 const aisle=aisles.find(a=>a.aisle===field(f,'aisle'))?.aisle??aisles[0]?.aisle??'';
 const locations=(await c.query('SELECT * FROM reporting.storage_locations WHERE zone_code=$1 AND aisle=$2 ORDER BY bay,level_no,position_no',[zone,aisle])).rows;
 const selected=locations.find(l=>l.location_code===field(f,'location'));
 const contents=selected?(await c.query('SELECT * FROM reporting.location_contents WHERE location_code=$1 ORDER BY sku',[selected.location_code])).rows:[];
 await c.query('COMMIT');return {zones,zone,aisles,aisle,locations,selected,contents};
 }catch(e){await c.query('ROLLBACK').catch(()=>{});throw e;}finally{c.release();}
}
