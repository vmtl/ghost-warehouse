import { notFound } from 'next/navigation';
import {CommandCenter} from '../command-center';
import {isModule} from '../../lib/command-center';
import { Dashboard, sections } from '../ui';
export const dynamic='force-dynamic';
export const runtime='nodejs';
export default async function Page({params,searchParams}:{params:Promise<{section:string}>;searchParams:Promise<Record<string,string|string[]|undefined>>}){
  const {section}=await params;
  if(section==='command-center') return <CommandCenter/>;
  if(isModule(section)) return <CommandCenter module={section}/>;
  if(section==='overview'||!sections.some(x=>x.id===section)) notFound();
  return <Dashboard section={section} filters={await searchParams}/>;
}
