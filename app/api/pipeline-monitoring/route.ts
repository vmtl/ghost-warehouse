import {readPipelineMonitoring} from '../../../lib/pipeline-monitoring';
export const dynamic='force-dynamic';
export const runtime='nodejs';
export async function GET(){const data=await readPipelineMonitoring();return Response.json(data,{status:data.scenarios.some(s=>s.available)?200:503,headers:{'Cache-Control':'no-store'}});}
