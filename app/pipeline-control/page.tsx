import type {Metadata} from 'next';
import PipelineCenter from './pipeline-center';
export const dynamic='force-static';
export const metadata:Metadata={title:'Pipeline Control Center',description:'Archived execution checkpoints, reconciliation, reproducibility and measured SQL performance.'};
export default function Page(){return <PipelineCenter/>;}
