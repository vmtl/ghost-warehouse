import type {Metadata} from 'next';
import ArchiveDashboard from './dashboard';
export const dynamic='force-static';
export const metadata:Metadata={title:'Archived Operations Intelligence',description:'Explore matched historical warehouse simulation data with interactive filters, trends and CSV exports.'};
export default function Page(){return <ArchiveDashboard/>;}
