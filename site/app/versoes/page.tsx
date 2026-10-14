import type { Metadata } from 'next';
import { fetchReleases, formatDate } from '@/lib/releases';
import { BetaBadge } from '@/components/BetaBadge';

export const revalidate = 600;
export const metadata: Metadata = { title: 'Versões · Tamashi' };

export default async function VersoesPage() {
  const releases = await fetchReleases();

  return (
    <div className="mx-auto max-w-page px-4 pt-block sm:px-6">
      <BetaBadge />
      <h1 className="mt-6 text-headline font-semibold tracking-tight">Versões</h1>
      <p className="mt-4 max-w-text text-lead text-muted">Tudo o que mudou em cada atualização. O Tamashi se atualiza sozinho e avisa na ilha.</p>

      {releases === null ? (
        <p role="status" className="mt-block max-w-text border-t border-line pt-8 text-muted">
          Não deu para carregar as versões agora. Volta daqui a pouco.
        </p>
      ) : (
        <ol className="mt-block max-w-text">
          {releases.map((r, i) => (
            <li key={r.version} className="border-t border-line py-8">
              <article>
                <header className="flex flex-wrap items-baseline gap-x-3 gap-y-1">
                  <h2 className="text-title font-semibold">v{r.version}</h2>
                  <time className="text-small text-muted" dateTime={r.publishedAt.toISOString()}>{formatDate(r.publishedAt)}</time>
                  {i === 0 && <span className="text-small font-medium text-accent">mais recente</span>}
                </header>
                <ul className="mt-4 list-disc space-y-1.5 pl-5 marker:text-muted">
                  {r.notes.map((n) => <li key={n}>{n}</li>)}
                </ul>
              </article>
            </li>
          ))}
        </ol>
      )}
    </div>
  );
}
