import type { Metadata } from 'next';
import { requireAdmin } from '@/lib/admin/guard';
import { AdminNav } from '@/components/admin/AdminNav';

export const metadata: Metadata = { title: 'Admin', robots: { index: false, follow: false } };
export const dynamic = 'force-dynamic';

export default async function AdminLayout({ children }: { children: React.ReactNode }) {
  await requireAdmin();
  return (
    <div className="mx-auto max-w-page px-4 pt-block sm:px-6">
      <h1 className="text-headline font-semibold tracking-tight">Painel</h1>
      <AdminNav />
      <div className="mt-8">{children}</div>
    </div>
  );
}
