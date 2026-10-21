import type { Metadata } from 'next';
import { pageMeta } from '@/lib/site';
import { fetchReleases, formatDate, type Release } from '@/lib/releases';
import { BaixarVersao } from '@/components/BaixarVersao';
import { ReleaseGaleria } from '@/components/ReleaseGaleria';

export const revalidate = 600;
export const metadata: Metadata = pageMeta('/versoes');

const mudancas = (n: number) => `${n} ${n === 1 ? 'mudança' : 'mudanças'}`;

// Versão anterior: fechada mostra só número, data e quantas mudanças; aberta,
// as notas e a mídia em miniatura.
function Anterior({ r }: { r: Release }) {
  return (
    <li className="border-t border-line">
      <details className="group">
        <summary className="flex cursor-pointer list-none flex-wrap items-baseline gap-x-3 gap-y-1 py-4 [&::-webkit-details-marker]:hidden">
          <span aria-hidden className="text-muted transition-transform group-open:rotate-90">›</span>
          <h3 className="font-semibold">v{r.version}</h3>
          <time className="text-small text-muted" dateTime={r.publishedAt.toISOString()}>{formatDate(r.publishedAt)}</time>
          <span className="text-small text-muted">
            {mudancas(r.notes.length)}{r.media.length > 0 && ` · ${r.media.length} ${r.media.length === 1 ? 'mídia' : 'mídias'}`}
          </span>
        </summary>
        <div className="pb-6 pl-5">
          <ul className="list-disc space-y-1.5 pl-5 marker:text-muted">
            {r.notes.map((n, i) => <li key={i}>{n}</li>)}
          </ul>
          {r.media.length > 0 && (
            <ul className="mt-4 grid grid-cols-2 gap-3 sm:grid-cols-3">
              {r.media.map((m) => (
                <li key={m.src}>
                  <figure>
                    {m.kind === 'video' ? (
                      <video src={m.src} controls muted playsInline preload="none" className="aspect-video w-full rounded-tile bg-surface object-contain" />
                    ) : (
                      <a href={m.src} target="_blank" rel="noopener">
                        {/* eslint-disable-next-line @next/next/no-img-element */}
                        <img src={m.src} alt={m.legenda} loading="lazy" className="aspect-video w-full rounded-tile bg-surface object-contain" />
                      </a>
                    )}
                    {m.legenda && <figcaption className="mt-1 text-caption text-muted">{m.legenda}</figcaption>}
                  </figure>
                </li>
              ))}
            </ul>
          )}
        </div>
      </details>
    </li>
  );
}

export default async function VersoesPage() {
  const releases = await fetchReleases();
  const [ultima, ...anteriores] = releases ?? [];

  return (
    <div className="mx-auto box-content max-w-[52rem] px-4 pt-block sm:px-6">
      <h1 className="text-headline font-semibold tracking-tight">Versões</h1>
      <p className="mt-4 max-w-text text-lead text-muted">Tudo o que mudou em cada atualização. O Tamashi se atualiza sozinho e avisa na ilha.</p>
      {ultima && <BaixarVersao version={ultima.version} />}

      {releases === null ? (
        <p role="status" className="mt-block max-w-text border-t border-line pt-8 text-muted">
          Não deu para carregar as versões agora. Volta daqui a pouco.
        </p>
      ) : (
        <>
          {ultima && (
            <article className="mt-block border-t border-line pt-8">
              <header className="flex flex-wrap items-baseline gap-x-3 gap-y-1">
                <h2 className="text-heading font-semibold tracking-tight">v{ultima.version}</h2>
                <time className="text-small text-muted" dateTime={ultima.publishedAt.toISOString()}>{formatDate(ultima.publishedAt)}</time>
                <span className="text-small font-medium text-accent">mais recente</span>
              </header>
              <ReleaseGaleria notes={ultima.notes} media={ultima.media} />
            </article>
          )}

          {anteriores.length > 0 && (
            <section className="mt-block">
              <h2 className="text-title font-semibold">Demais versões</h2>
              <ol className="mt-4 border-b border-line">
                {anteriores.map((r) => <Anterior key={r.version} r={r} />)}
              </ol>
            </section>
          )}
        </>
      )}
    </div>
  );
}
