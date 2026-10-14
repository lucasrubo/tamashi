import type { Metadata } from 'next';
import { fetchReleases, formatDate } from '@/lib/releases';
import { BetaBadge } from '@/components/BetaBadge';

export const revalidate = 600;
export const metadata: Metadata = { title: 'Versões · Tamashi' };

export default async function VersoesPage() {
  const releases = await fetchReleases();

  return (
    <div className="mx-auto max-w-3xl px-4 py-16">
      <BetaBadge />
      <h1 className="mt-4 text-4xl font-semibold tracking-tight">Versões</h1>
      <p className="mt-2 text-muted">Tudo o que mudou em cada atualização. O Tamashi se atualiza sozinho e avisa na ilha.</p>

      {releases === null ? (
        <p className="mt-12 rounded-2xl border border-line bg-surface p-6 text-muted">
          Não deu para carregar as versões agora. Volta daqui a pouco.
        </p>
      ) : (
        <ol className="mt-12 space-y-10 border-l border-line pl-6">
          {releases.map((r, i) => (
            <li key={r.version} className="relative">
              <span className={`absolute -left-[31px] top-1.5 size-3 rounded-full ${i === 0 ? 'bg-accent' : 'bg-line'}`} />
              <div className="flex items-baseline gap-3">
                <h2 className="text-xl font-semibold">v{r.version}</h2>
                <time className="text-sm text-muted" dateTime={r.publishedAt.toISOString()}>{formatDate(r.publishedAt)}</time>
                {i === 0 && <span className="rounded-full bg-accent/15 px-2 py-0.5 text-xs text-accent">mais recente</span>}
              </div>
              <ul className="mt-3 list-disc space-y-1 pl-5 text-fg/90">
                {r.notes.map((n) => <li key={n}>{n}</li>)}
              </ul>
            </li>
          ))}
        </ol>
      )}
    </div>
  );
}
