import type { Metadata } from 'next';
import Link from 'next/link';
import type { ReactNode } from 'react';
import './globals.css';
export const metadata: Metadata = {
  title: {default: 'Ghost Warehouse | Operations Intelligence', template:'%s | Ghost Warehouse'},
  description:'A synthetic automotive performance parts warehouse and data engineering portfolio.'
};
export default function RootLayout({children}:{children:ReactNode}) {
  return <html lang="en"><body><nav aria-label="Portfolio sections" className="portfolio-nav"><Link href="/" className="portfolio-brand">GHOST / WAREHOUSE</Link><Link href="/command-center">Command Center</Link><Link href="/operations">Operations</Link><Link href="/receiving">Receiving</Link><Link href="/icqa">ICQA</Link><Link href="/data-engineering">Data Engineering</Link><Link href="/predictive-analytics">Predictive Analytics</Link><Link href="/experiment-comparison">Receiving Study</Link><Link href="/pipeline-monitoring">Pipeline Evidence</Link><Link href="/research-evidence">Research Archive</Link></nav>{children}</body></html>;
}
