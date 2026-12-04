import type { Metadata } from 'next';
import type { ReactNode } from 'react';
import './globals.css';
import ArchiveMasthead from './archive-masthead';
export const metadata: Metadata = {
  title: {default: 'Ghost Warehouse | Operations Intelligence', template:'%s | Ghost Warehouse'},
  description:'A synthetic automotive performance parts warehouse and data engineering portfolio.'
};
export default function RootLayout({children}:{children:ReactNode}) {
  return <html lang="en"><body><ArchiveMasthead/>{children}</body></html>;
}
