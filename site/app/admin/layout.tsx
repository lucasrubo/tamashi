import type { Metadata, Viewport } from 'next';
import { requireAdmin } from '@/lib/admin/guard';
import { AdminNav } from '@/components/admin/AdminNav';
import { SiteShell } from '@/components/SiteShell';
import { siteMetadata } from '@/lib/site';

// Root layout próprio: o admin fica fora de [lang], só em pt-BR.
export const metadata: Metadata = { ...siteMetadata('pt'), title: 'Admin', robots: { index: false, follow: false } };
export const viewport: Viewport = { themeColor: '#0e0e12', colorScheme: 'dark' };
export const dynamic = 'force-dynamic';

export default async function AdminLayout({ children }: { children: React.ReactNode }) {
  await requireAdmin();
  return (
    <SiteShell lang="pt">
      <div className="mx-auto max-w-page px-4 pt-block sm:px-6">
        <h1 className="text-headline font-semibold tracking-tight">Painel</h1>
        <AdminNav />
        <div className="mt-8">{children}</div>
      </div>
    </SiteShell>
  );
}
