import type { Metadata } from 'next';
import { pageMeta } from '@/lib/site';
import { fetchReleases, formatDate, type Release } from '@/lib/releases';
import { BaixarVersao } from '@/components/BaixarVersao';
import { ReleaseGaleria } from '@/components/ReleaseGaleria';
import { localized, type Lang } from '@/lib/i18n';
import { getLang } from '@/lib/i18n-server';

export const revalidate = 600;
export async function generateMetadata(): Promise<Metadata> {
  return pageMeta('/versoes', await getLang());
}

// As notas vêm do banco e ficam em pt-BR; só o texto em volta muda de idioma.
const T = localized({
  pt: {
    title: 'Versões', lead: 'Tudo o que mudou em cada atualização. O Tamashi se atualiza sozinho e avisa na ilha.',
    error: 'Não deu para carregar as versões agora. Volta daqui a pouco.', latest: 'mais recente', older: 'Demais versões',
    changes: (n: number) => `${n} ${n === 1 ? 'mudança' : 'mudanças'}`, media: (n: number) => `${n} ${n === 1 ? 'mídia' : 'mídias'}`,
  },
  en: {
    title: 'Releases', lead: 'Everything that changed in each update. Tamashi updates itself and lets you know on the island.',
    error: 'Couldn\u2019t load the releases right now. Try again in a bit.', latest: 'latest', older: 'Earlier releases',
    changes: (n: number) => `${n} ${n === 1 ? 'change' : 'changes'}`, media: (n: number) => `${n} ${n === 1 ? 'image or video' : 'images and videos'}`,
  },
});

// Versão anterior: fechada mostra só número, data e quantas mudanças; aberta,
// as notas e a mídia em miniatura.
function Anterior({ r, lang }: { r: Release; lang: Lang }) {
  const t = T[lang];
  return (
    <li className="border-t border-line">
      <details className="group">
        <summary className="flex cursor-pointer list-none flex-wrap items-baseline gap-x-3 gap-y-1 py-4 [&::-webkit-details-marker]:hidden">
          <span aria-hidden className="text-muted transition-transform group-open:rotate-90">›</span>
          <h3 className="font-semibold">v{r.version}</h3>
          <time className="text-small text-muted" dateTime={r.publishedAt.toISOString()}>{formatDate(r.publishedAt, lang)}</time>
          <span className="text-small text-muted">
            {t.changes(r.notes.length)}{r.media.length > 0 && ` · ${t.media(r.media.length)}`}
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
  const lang = await getLang();
  const t = T[lang];
  const releases = await fetchReleases();
  const [ultima, ...anteriores] = releases ?? [];

  return (
    <div className="mx-auto box-content max-w-[52rem] px-4 pt-block sm:px-6">
      <h1 className="text-headline font-semibold tracking-tight">{t.title}</h1>
      <p className="mt-4 max-w-text text-lead text-muted">{t.lead}</p>
      {ultima && <BaixarVersao version={ultima.version} />}

      {releases === null ? (
        <p role="status" className="mt-block max-w-text border-t border-line pt-8 text-muted">
          {t.error}
        </p>
      ) : (
        <>
          {ultima && (
            <article className="mt-block border-t border-line pt-8">
              <header className="flex flex-wrap items-baseline gap-x-3 gap-y-1">
                <h2 className="text-heading font-semibold tracking-tight">v{ultima.version}</h2>
                <time className="text-small text-muted" dateTime={ultima.publishedAt.toISOString()}>{formatDate(ultima.publishedAt, lang)}</time>
                <span className="text-small font-medium text-accent">{t.latest}</span>
              </header>
              <ReleaseGaleria notes={ultima.notes} media={ultima.media} />
            </article>
          )}

          {anteriores.length > 0 && (
            <section className="mt-block">
              <h2 className="text-title font-semibold">{t.older}</h2>
              <ol className="mt-4 border-b border-line">
                {anteriores.map((r) => <Anterior key={r.version} r={r} lang={lang} />)}
              </ol>
            </section>
          )}
        </>
      )}
    </div>
  );
}
