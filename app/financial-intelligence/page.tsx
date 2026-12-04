import type {Metadata} from 'next';
import FinancialCenter from './financial-center';
export const dynamic='force-static';
export const metadata:Metadata={title:'Financial Intelligence',description:'Archived financial outcomes, modeled operating margins and cost sensitivity.'};
export default function Page(){return <FinancialCenter/>;}
