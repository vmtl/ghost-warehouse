import { notFound } from 'next/navigation';
import { Dashboard, sections } from '../ui';
export const dynamic='force-dynamic';
export const runtime='nodejs';
export default async function Page({params}:{params:Promise<{section:string}>}){
  const {section}=await params;
  if(section==='overview'||!sections.some(x=>x.id===section)) notFound();
  return <Dashboard section={section}/>;
}
