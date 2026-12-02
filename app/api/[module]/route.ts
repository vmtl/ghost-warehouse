import {isModule,readModule} from '../../../lib/command-center';
export const runtime='nodejs';
export const dynamic='force-dynamic';
export async function GET(_request:Request,{params}:{params:Promise<{module:string}>}){
  const {module}=await params;
  if(!isModule(module)) return Response.json({error:'Not found'},{status:404});
  try{return Response.json(await readModule(module),{headers:{'Cache-Control':'no-store'}});}
  catch{return Response.json({error:'Command Center reporting unavailable'},{status:503,headers:{'Cache-Control':'no-store'}});}
}
