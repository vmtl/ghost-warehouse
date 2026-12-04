import type {Metadata} from 'next';
import PredictiveCenter from './predictive-center';
export const dynamic='force-static';
export const metadata:Metadata={title:'Predictive Research Center',description:'Controlled purchasing-policy research and transparent forecasting methods.'};
export default function Page(){return <PredictiveCenter/>;}
