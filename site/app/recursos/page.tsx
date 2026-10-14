import type { Metadata } from 'next';
import { RECURSOS } from '@/content/recursos';
import { DemoVideo } from '@/components/DemoVideo';
import { IslandDemo } from '@/components/IslandDemo';
import { BetaBadge } from '@/components/BetaBadge';

export const metadata: Metadata = { title: 'Recursos · Tamashi' };

export default function RecursosPage() {
  return (
    <div className="mx-auto max-w-6xl px-4 py-16">
      <BetaBadge />
      <h1 className="mt-4 text-4xl font-semibold tracking-tight">Recursos</h1>
      <p className="mt-2 max-w-2xl text-muted">Tudo o que o Tamashi faz hoje. Ele está em beta: a lista cresce a cada versão.</p>

      <nav className="mt-8 flex flex-wrap gap-2 text-sm">
        {RECURSOS.map((r) => (
          <a key={r.id} href={`#${r.id}`} className="rounded-full border border-line px-3 py-1 text-muted hover:border-accent/50 hover:text-fg">{r.title}</a>
        ))}
      </nav>

      <div className="mt-16 space-y-24">
        {RECURSOS.map((r, i) => (
          <section key={r.id} id={r.id} className="grid scroll-mt-24 items-center gap-8 md:grid-cols-2">
            <div className={i % 2 ? 'md:order-2' : ''}>
              <h2 className="text-2xl font-semibold">{r.title}</h2>
              <p className="mt-3 text-muted">{r.text}</p>
              {r.bullets.length > 0 && (
                <ul className="mt-4 space-y-1.5 text-sm">
                  {r.bullets.map((b) => <li key={b} className="flex gap-2"><span className="text-accent">•</span>{b}</li>)}
                </ul>
              )}
            </div>
            {(r.take || r.tab) && (
              <div>
                {r.take
                  ? <DemoVideo take={r.take} fallback={<IslandDemo scene={{ expanded: true, tab: r.tab }} />} />
                  : <IslandDemo scene={{ expanded: true, tab: r.tab }} />}
              </div>
            )}
          </section>
        ))}
      </div>
    </div>
  );
}
