import type { Metadata } from 'next';
import { pageMeta } from '@/lib/site';
import { ATALHOS, GESTOS } from '@/content/atalhos';
import { localized } from '@/lib/i18n';
import { getLang } from '@/lib/i18n-server';

export async function generateMetadata(): Promise<Metadata> {
  return pageMeta('/atalhos', await getLang());
}

const T = localized({
  pt: { title: 'Atalhos', lead: 'O Tamashi foi feito para o teclado. Estes são os atalhos que já funcionam no beta.', gestures: 'Gestos com o mouse' },
  en: { title: 'Shortcuts', lead: 'Tamashi was made for the keyboard. These are the shortcuts that already work in the beta.', gestures: 'Mouse gestures' },
});

export default async function AtalhosPage() {
  const lang = await getLang();
  const t = T[lang];
  return (
    <div className="mx-auto max-w-page px-4 pt-block sm:px-6">
      <h1 className="text-headline font-semibold tracking-tight">{t.title}</h1>
      <p className="mt-4 max-w-text text-lead text-muted">{t.lead}</p>

      {/* Só as teclas e o que fazem: sem vídeo nem ilha de exemplo, como nos Recursos. */}
      <div className="mt-block grid gap-x-12 md:grid-cols-2">
        {ATALHOS[lang].map((a) => (
          <article key={a.title} className="border-t border-line py-8">
            <p className="flex flex-wrap items-center gap-1.5">
              {a.keys.map((k, i) => (
                <span key={k} className="flex items-center gap-1.5">
                  {i > 0 && <span aria-hidden className="text-muted">+</span>}
                  <kbd className="inline-flex min-w-9 items-center justify-center rounded-key border border-line bg-surface px-2.5 py-1.5 font-sans text-small text-fg shadow-key">{k}</kbd>
                </span>
              ))}
            </p>
            <h2 className="mt-4 text-title font-semibold">{a.title}</h2>
            <p className="mt-2 max-w-text text-muted">{a.text}</p>
          </article>
        ))}
      </div>

      <section className="mt-section">
        <h2 className="text-heading font-semibold tracking-tight">{t.gestures}</h2>
        <dl className="mt-8 grid gap-x-12 sm:grid-cols-2">
          {GESTOS[lang].map((g) => (
            <div key={g.title} className="border-t border-line py-6">
              <dt className="font-medium">{g.title}</dt>
              <dd className="mt-1 text-muted">{g.text}</dd>
            </div>
          ))}
        </dl>
      </section>
    </div>
  );
}
