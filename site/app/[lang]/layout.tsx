import type { Metadata, Viewport } from 'next';
import { SiteShell } from '@/components/SiteShell';
import { LANGS } from '@/lib/i18n';
import { getLang } from '@/lib/i18n-server';
import { siteMetadata } from '@/lib/site';

// pt é servido sem prefixo (o proxy reescreve /x para /pt/x); en fica em /en.
// Outro valor no segmento cai no notFound do getLang.
export function generateStaticParams() {
  return LANGS.map((lang) => ({ lang }));
}

export async function generateMetadata(): Promise<Metadata> {
  return siteMetadata(await getLang());
}

export const viewport: Viewport = {
  themeColor: '#0e0e12',
  colorScheme: 'dark',
};

export default async function RootLayout({ children }: { children: React.ReactNode }) {
  return <SiteShell lang={await getLang()}>{children}</SiteShell>;
}
