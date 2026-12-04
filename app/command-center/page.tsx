import type {Metadata} from 'next';
import Center from './center';
export const dynamic='force-static';
export const metadata:Metadata={title:'Warehouse Command Center',description:'Unified navigation and archived warehouse intelligence for Ghost Warehouse.'};
export default function Page(){return <Center/>;}
