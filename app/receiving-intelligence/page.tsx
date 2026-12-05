import type {Metadata} from 'next';
import ReceivingCenter from './receiving-center';
export const dynamic='force-static';
export const metadata:Metadata={title:'Receiving & Storage Intelligence',description:'Matched historical inbound receiving and storage optimization analysis.'};
export default function Page(){return <ReceivingCenter/>;}
