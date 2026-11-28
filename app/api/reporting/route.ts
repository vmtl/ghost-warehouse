import { readSnapshot } from '../../../lib/reporting';
export const runtime='nodejs';
export const dynamic='force-dynamic';
export async function GET(){
  try{return Response.json(await readSnapshot(),{headers:{'Cache-Control':'public, s-maxage=60, stale-while-revalidate=120'}});}
  catch{return Response.json({error:'Reporting unavailable'},{status:503,headers:{'Cache-Control':'no-store'}});}
}
