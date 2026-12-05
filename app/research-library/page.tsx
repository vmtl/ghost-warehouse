import type {Metadata} from 'next';
import Library from './library';
export const dynamic='force-static';
export const metadata:Metadata={title:'Research Evidence Library',description:'Source-pinned studies, methods, validation records and limitations for Ghost Warehouse.'};
export default function Page(){return <Library/>;}
