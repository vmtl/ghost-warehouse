import {readEngineering} from '../../../lib/data-engineering';
export const dynamic='force-dynamic';
export const runtime='nodejs';
export async function GET(){try{return Response.json(await readEngineering(),{headers:{'Cache-Control':'no-store'}})}catch{return Response.json({error:'Warehouse reporting unavailable'},{status:503,headers:{'Cache-Control':'no-store'}})}}
