import type { Metadata } from 'next';
import { Geist } from 'next/font/google';
import { SiteHeader } from '@/components/SiteHeader';
import { SiteFooter } from '@/components/SiteFooter';
import { SiteScroll } from '@/components/SiteScroll';
import './globals.css';

const geist = Geist({ variable: '--font-geist-sans', subsets: ['latin'] });

export const metadata: Metadata = {
  title: 'Tamashi · beta fechado',
  description: 'A barra do Windows vira uma ilha viva: apps, pesquisa, controles e mídia. Beta fechado, lançamento em breve.',
  icons: { icon: '/icon.png' },
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="pt-BR" data-theme="branco">
      <body className={`${geist.variable} font-sans antialiased`}>
        <SiteHeader />
        <SiteScroll>
          <main>{children}</main>
          <SiteFooter />
        </SiteScroll>
      </body>
    </html>
  );
}
