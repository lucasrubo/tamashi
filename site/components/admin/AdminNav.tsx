'use client';

import Link from 'next/link';
import { usePathname } from 'next/navigation';

const ABAS = [
  { href: '/admin', label: 'Visão geral' },
  { href: '/admin/crescimento', label: 'Crescimento' },
  { href: '/admin/crashes', label: 'Crashes' },
  { href: '/admin/feedback', label: 'Feedback' },
  { href: '/admin/usuarios', label: 'Usuários' },
  { href: '/admin/versoes', label: 'Versões' },
];

export function AdminNav() {
  const path = usePathname();
  return (
    <nav aria-label="Painel" className="mt-6 flex flex-wrap gap-x-5 gap-y-2 border-b border-line pb-3 text-small">
      {ABAS.map((a) => {
        const atual = a.href === '/admin' ? path === '/admin' : path.startsWith(a.href);
        return (
          <Link key={a.href} href={a.href} aria-current={atual ? 'page' : undefined}
            className={atual ? 'font-medium text-accent' : 'text-muted hover:text-fg'}>
            {a.label}
          </Link>
        );
      })}
    </nav>
  );
}
