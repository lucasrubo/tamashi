import type { Metadata } from 'next';
import { pageMeta } from '@/lib/site';
import { RECURSOS } from '@/content/recursos';
import { localized } from '@/lib/i18n';
import { getLang } from '@/lib/i18n-server';

export async function generateMetadata(): Promise<Metadata> {
  return pageMeta('/recursos', await getLang());
}

const T = localized({
  pt: { title: 'Recursos', lead: 'Tudo o que o Tamashi faz hoje. Ele está em beta: a lista cresce a cada versão.', nav: 'Recursos nesta página' },
  en: { title: 'Features', lead: 'Everything Tamashi does today. It’s in beta: the list grows with every release.', nav: 'Features on this page' },
});

export default async function RecursosPage() {
  const lang = await getLang();
  const t = T[lang];
  const recursos = RECURSOS[lang];
  return (
    <div className="mx-auto max-w-page px-4 pt-block sm:px-6">
      <h1 className="text-headline font-semibold tracking-tight">{t.title}</h1>
      <p className="mt-4 max-w-text text-lead text-muted">{t.lead}</p>

      <nav aria-label={t.nav} className="mt-8">
        <ul className="flex flex-wrap gap-x-5 gap-y-2 text-small text-muted">
          {recursos.map((r) => (
            <li key={r.id}><a href={`#${r.id}`} className="hover:text-fg">{r.title}</a></li>
          ))}
        </ul>
      </nav>

      <div className="mt-block">
        {recursos.map((r) => (
          <section key={r.id} id={r.id} aria-labelledby={`${r.id}-titulo`} className="grid scroll-mt-24 gap-x-12 gap-y-4 border-t border-line py-12 md:grid-cols-4">
            <h2 id={`${r.id}-titulo`} className="text-title font-semibold">{r.title}</h2>
            <div className="md:col-span-3">
              <p className="max-w-text text-muted">{r.text}</p>
              {r.bullets.length > 0 && (
                <ul className="mt-4 max-w-text list-disc space-y-1.5 pl-5 marker:text-accent">
                  {r.bullets.map((b) => <li key={b}>{b}</li>)}
                </ul>
              )}
            </div>
          </section>
        ))}
      </div>
    </div>
  );
}
