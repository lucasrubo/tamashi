import type { ReactNode } from 'react';
import { Geist } from 'next/font/google';
import { Analytics } from '@vercel/analytics/next';
import { SpeedInsights } from '@vercel/speed-insights/next';
import { SiteHeader } from './SiteHeader';
import { SiteFooter } from './SiteFooter';
import { SiteScroll } from './SiteScroll';
import { LangProvider } from '@/lib/i18n-client';
import { HTML_LANG, type Lang } from '@/lib/i18n';
import '@/app/globals.css';

const geist = Geist({ variable: '--font-geist-sans', subsets: ['latin'] });

// O documento inteiro: o site (por idioma) e o admin (só pt-BR) são root layouts separados.
export function SiteShell({ lang, children }: { lang: Lang; children: ReactNode }) {
  return (
    <html lang={HTML_LANG[lang]} data-theme="branco">
      <body className={`${geist.variable} font-sans antialiased`}>
        <LangProvider lang={lang}>
          <SiteHeader />
          <SiteScroll>
            <main>{children}</main>
            <SiteFooter lang={lang} />
          </SiteScroll>
        </LangProvider>
        <Analytics />
        <SpeedInsights />
      </body>
    </html>
  );
}
