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
    <header className="z-40 sm:sticky sm:top-0 border-b border-line bg-bg/90 backdrop-blur">
      <div className="mx-auto flex max-w-page flex-wrap items-center gap-x-6 gap-y-2 px-4 py-3 sm:px-6">
        <Link href="/" className="flex items-center gap-2 font-semibold">
          <Image src="/icon.png" alt="" width={24} height={24} />
          Tamashi
        </Link>
        <BetaBadge />
        <nav aria-label="Principal" className="ml-auto flex items-center gap-4 text-small text-muted">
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
