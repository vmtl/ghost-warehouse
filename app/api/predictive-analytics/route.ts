import {readPredictive} from '../../../lib/predictive-analytics';
export const dynamic='force-dynamic';
export const runtime='nodejs';
export async function GET(){try{return Response.json(await readPredictive(),{headers:{'Cache-Control':'no-store'}})}catch{return Response.json({error:'Predictive reporting unavailable'},{status:503,headers:{'Cache-Control':'no-store'}})}}
