import type { Metadata } from 'next';
import { pageMeta } from '@/lib/site';
import { fetchReleases, formatDate, type Release } from '@/lib/releases';
import { BaixarVersao } from '@/components/BaixarVersao';
import { localized, type Lang } from '@/lib/i18n';
import { getLang } from '@/lib/i18n-server';

export const revalidate = 600;
export async function generateMetadata(): Promise<Metadata> {
  return pageMeta('/versoes', await getLang());
}

// As notas ficam como foram publicadas; só o texto em volta muda de idioma.
const T = localized({
  pt: {
    title: 'Versões', lead: 'Tudo o que mudou em cada atualização. O Tamashi se atualiza sozinho e avisa na ilha.',
    latest: 'mais recente', older: 'Demais versões',
    changes: (n: number) => `${n} ${n === 1 ? 'mudança' : 'mudanças'}`,
  },
  en: {
    title: 'Releases', lead: 'Everything that changed in each update. Tamashi updates itself and lets you know on the island.',
    latest: 'latest', older: 'Earlier releases',
    changes: (n: number) => `${n} ${n === 1 ? 'change' : 'changes'}`,
  },
});

// Versão anterior: fechada mostra só número, data e quantas mudanças; aberta, as notas.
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
            {t.changes(r.notes.length)}
          </span>
        </summary>
        <div className="pb-6 pl-5">
          <ul className="list-disc space-y-1.5 pl-5 marker:text-muted">
            {r.notes.map((n, i) => <li key={i}>{n}</li>)}
          </ul>
        </div>
      </details>
    </li>
  );
}

export default async function VersoesPage() {
  const lang = await getLang();
  const t = T[lang];
  const releases = await fetchReleases();
  const [ultima, ...anteriores] = releases;

  return (
    <div className="mx-auto box-content max-w-[52rem] px-4 pt-block sm:px-6">
      <h1 className="text-headline font-semibold tracking-tight">{t.title}</h1>
      <p className="mt-4 max-w-text text-lead text-muted">{t.lead}</p>
      <BaixarVersao lang={lang} />

          {ultima && (
            <article className="mt-block border-t border-line pt-8">
              <header className="flex flex-wrap items-baseline gap-x-3 gap-y-1">
                <h2 className="text-heading font-semibold tracking-tight">v{ultima.version}</h2>
                <time className="text-small text-muted" dateTime={ultima.publishedAt.toISOString()}>{formatDate(ultima.publishedAt, lang)}</time>
                <span className="text-small font-medium text-accent">{t.latest}</span>
              </header>
              <ul className="mt-6 list-disc space-y-1.5 pl-5 marker:text-muted">
                {ultima.notes.map((n, i) => <li key={i}>{n}</li>)}
              </ul>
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
    </div>
  );
}
