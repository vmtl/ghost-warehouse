import {readExperiment} from '../../../lib/experiment-comparison';
export const dynamic='force-dynamic';
export const runtime='nodejs';
export async function GET(){try{return Response.json(await readExperiment(),{headers:{'Cache-Control':'no-store'}});}catch{return Response.json({error:'Experiment comparison unavailable'},{status:503,headers:{'Cache-Control':'no-store'}});}}
