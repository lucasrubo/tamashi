import type { Metadata } from 'next';
import { RECURSOS } from '@/content/recursos';
import { DemoVideo } from '@/components/DemoVideo';
import { IslandDemo } from '@/components/IslandDemo';
import { BetaBadge } from '@/components/BetaBadge';

export const metadata: Metadata = { title: 'Recursos · Tamashi' };

export default function RecursosPage() {
  return (
    <div className="mx-auto max-w-page px-4 pt-block sm:px-6">
      <BetaBadge />
      <h1 className="mt-6 text-headline font-semibold tracking-tight">Recursos</h1>
      <p className="mt-4 max-w-text text-lead text-muted">Tudo o que o Tamashi faz hoje. Ele está em beta: a lista cresce a cada versão.</p>

      <nav aria-label="Recursos nesta página" className="mt-8">
        <ul className="flex flex-wrap gap-x-5 gap-y-2 text-small text-muted">
          {RECURSOS.map((r) => (
            <li key={r.id}><a href={`#${r.id}`} className="hover:text-fg">{r.title}</a></li>
          ))}
        </ul>
      </nav>

      <div className="mt-block">
        {RECURSOS.map((r) => {
          const stage = (
            <div className="rounded-island bg-surface p-4 sm:p-8">
              <IslandDemo scene={{ expanded: true, tab: r.tab }} />
            </div>
          );
          return (
            <section key={r.id} id={r.id} aria-labelledby={`${r.id}-titulo`} className="grid scroll-mt-24 gap-x-12 gap-y-4 border-t border-line py-12 md:grid-cols-4">
              <h2 id={`${r.id}-titulo`} className="text-title font-semibold">{r.title}</h2>
              <div className="md:col-span-3">
                <p className="max-w-text text-muted">{r.text}</p>
                {r.bullets.length > 0 && (
                  <ul className="mt-4 max-w-text list-disc space-y-1.5 pl-5 marker:text-accent">
                    {r.bullets.map((b) => <li key={b}>{b}</li>)}
                  </ul>
                )}
                {(r.take || r.tab) && (
                  <div className="mt-8">{r.take ? <DemoVideo take={r.take} fallback={stage} /> : stage}</div>
                )}
              </div>
            </section>
          );
        })}
      </div>
    </div>
  );
}
