import {modules} from './command-center/modules';
import styles from './workspace-nav.module.css';
const short:Record<typeof modules[number]['key'],string>={overview:'Command Center',operations:'Operations',receiving:'Receiving',inventory:'Inventory & ICQA',finance:'Financial',predictive:'Predictive',engineering:'Data Engineering',pipelines:'Pipelines',research:'Research'};
export default function WorkspaceNav({active}:{active:typeof modules[number]['key']}){
return <nav className={styles.nav} aria-label="Archive workspace modules">{modules.map(m=><a key={m.key} href={m.href} aria-current={m.key===active?'page':undefined} title={m.label}>{short[m.key]}</a>)}</nav>;
}
