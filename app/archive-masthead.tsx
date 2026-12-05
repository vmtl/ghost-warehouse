'use client';
import {useEffect,useRef} from 'react';
import {usePathname} from 'next/navigation';
import styles from './archive-masthead.module.css';
const archiveRoutes=new Set(['/','/portfolio','/command-center','/archived-operations','/data-engineering','/pipeline-control','/inventory-intelligence','/receiving-intelligence','/financial-intelligence','/predictive-research','/research-library']);
export default function ArchiveMasthead(){
  const pathname=usePathname(),bar=useRef<HTMLDivElement>(null);
  const enabled=archiveRoutes.has(pathname);
  useEffect(()=>{
    if(!enabled||!bar.current)return;
    const node=bar.current,motion=window.matchMedia('(prefers-reduced-motion: reduce)');
    let frame=0;
    const update=()=>{
      frame=0;
      const progress=Math.max(0,Math.min(1,window.scrollY/120));
      node.style.setProperty('--progress',String(motion.matches?(progress>=0.5?1:0):progress));
    };
    const queue=()=>{if(!frame)frame=window.requestAnimationFrame(update);};
    update();
    window.addEventListener('scroll',queue,{passive:true});
    window.addEventListener('resize',queue);
    motion.addEventListener('change',queue);
    return ()=>{if(frame)window.cancelAnimationFrame(frame);window.removeEventListener('scroll',queue);window.removeEventListener('resize',queue);motion.removeEventListener('change',queue);};
  },[enabled,pathname]);
  if(!enabled)return null;
  return <div className={styles.spacer} data-archive-masthead><div ref={bar} className={styles.bar} data-testid="archive-masthead" role="banner"><a className={styles.brand} href="/" aria-label="Ghost Warehouse — portfolio home" data-testid="archive-wordmark">GHOST <span>WAREHOUSE</span></a><span className={styles.subtitle} aria-hidden="true">OPERATIONS INTELLIGENCE</span></div></div>;
}
