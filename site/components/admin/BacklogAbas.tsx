import Link from 'next/link';

const ABAS = [
  { href: '/admin/backlog', label: 'Backlog' },
  { href: '/admin/backlog/feedback', label: 'Feedbacks' },
];

// As duas listas do Backlog: o que fazer e os feedbacks que chegam (e viram itens).
export function BacklogAbas({ atual }: { atual: string }) {
  return (
    <nav aria-label="Backlog" className="flex gap-2">
      {ABAS.map((a) => (
        <Link key={a.href} href={a.href} aria-current={a.href === atual ? 'page' : undefined}
          className={`rounded-full border px-4 py-1.5 text-small font-medium ${a.href === atual ? 'border-accent bg-accent text-bg' : 'border-line hover:border-accent'}`}>
          {a.label}
        </Link>
      ))}
    </nav>
  );
}
