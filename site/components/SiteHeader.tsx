import Link from 'next/link';
import Image from 'next/image';
import { BetaBadge } from './BetaBadge';
import { ThemePicker } from './ThemePicker';

const NAV = [
  { href: '/recursos', label: 'Recursos' },
  { href: '/atalhos', label: 'Atalhos' },
  { href: '/versoes', label: 'Versões' },
];

export function SiteHeader() {
  return (
    <header className="sticky top-0 z-40 border-b border-line/60 bg-bg/80 backdrop-blur">
      <div className="mx-auto flex max-w-6xl flex-wrap items-center gap-x-6 gap-y-2 px-4 py-3">
        <Link href="/" className="flex items-center gap-2 font-semibold">
          <Image src="/icon.png" alt="" width={24} height={24} />
          Tamashi
        </Link>
        <BetaBadge className="hidden sm:inline-flex" />
        <nav className="ml-auto flex items-center gap-4 text-sm text-muted">
          {NAV.map((n) => (
            <Link key={n.href} href={n.href} className="hover:text-fg">{n.label}</Link>
          ))}
          <Link href="/#lista" className="rounded-full bg-accent px-3 py-1 font-medium text-bg">Entrar na lista</Link>
        </nav>
        <ThemePicker />
      </div>
    </header>
  );
}
