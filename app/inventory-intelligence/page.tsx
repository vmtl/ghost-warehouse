import type {Metadata} from 'next';
import InventoryCenter from './inventory-center';
export const dynamic='force-static';
export const metadata:Metadata={title:'ICQA & Inventory Intelligence',description:'Archived cycle-count assignments, inventory ledger validation and storage snapshots.'};
export default function Page(){return <InventoryCenter/>;}
