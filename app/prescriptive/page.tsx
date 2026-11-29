import {Dashboard} from '../ui';
export const dynamic='force-dynamic';
export const runtime='nodejs';
export default async function Page({searchParams}:{searchParams:Promise<Record<string,string|string[]|undefined>>}){return <Dashboard section="prescriptive" filters={await searchParams}/>;}
