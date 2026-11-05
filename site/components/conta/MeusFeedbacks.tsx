'use client';
import Link from 'next/link';
import { useState } from 'react';
import { Texto } from '@/components/FeedbackBoard';
import { stageOf, type Stage } from '@/lib/feedback';
import { formatDate } from '@/lib/releases';
import { localized, withLang, type Lang } from '@/lib/i18n';

export type MeuFeedback = { id: number; created_at: string; kind: string; message: string; status: string; fixed_in: string | null; public: boolean };

const POR_PAGINA = 3;

const T = localized({
  pt: {
    bug: 'Bug', idea: 'Ideia', public: 'No mural', empty: 'Você ainda não mandou feedback. No app, abra a Config e vá em Feedback.',
    board: 'Ver o mural', count: (n: number) => (n === 1 ? '1 enviado' : `${n} enviados`), shipped: (n: number) => (n === 1 ? '1 incluído' : `${n} incluídos`),
    prev: 'Mais recentes', next: 'Mais antigos', page: (p: number, t: number) => `Página ${p} de ${t}`, pages: 'Páginas dos feedbacks',
  },
  en: {
    bug: 'Bug', idea: 'Idea', public: 'On the board', empty: 'You haven’t sent any feedback yet. In the app, open Settings and go to Feedback.',
    board: 'See the board', count: (n: number) => `${n} sent`, shipped: (n: number) => `${n} shipped`,
    prev: 'Newer', next: 'Older', page: (p: number, t: number) => `Page ${p} of ${t}`, pages: 'Feedback pages',
  },
});

const TOM: Record<Stage['tone'], string> = {
  done: 'bg-accent/18 text-accent',
  doing: 'bg-fg/10 text-fg',
  waiting: 'bg-fg/6 text-muted',
  no: 'bg-danger/12 text-danger',
};

// Os feedbacks que a pessoa mandou pelo app, com o andamento de cada um: os 3 mais
// recentes primeiro e o resto em páginas de 3 (a lista já veio inteira do servidor).
export function MeusFeedbacks({ itens, lang }: { itens: MeuFeedback[]; lang: Lang }) {
  const t = T[lang];
  const [pagina, setPagina] = useState(0);
  if (!itens.length) {
    return (
      <p className="text-small text-muted">
        {t.empty} <Link href={withLang('/feedback', lang)} className="font-medium text-fg hover:text-accent">{t.board}</Link>
      </p>
    );
  }
  const incluidos = itens.filter((f) => f.status === 'resolvido').length;
  const total = Math.ceil(itens.length / POR_PAGINA);
  const atual = Math.min(pagina, total - 1);
  const visiveis = itens.slice(atual * POR_PAGINA, (atual + 1) * POR_PAGINA);
  const botao = 'rounded-full border border-line px-3 py-1 text-small font-medium transition-colors enabled:hover:border-accent enabled:hover:text-accent disabled:opacity-40';

  return (
    <div>
      <p className="text-small text-muted">
        {t.count(itens.length)}{incluidos > 0 && ` · ${t.shipped(incluidos)}`} · <Link href={withLang('/feedback', lang)} className="font-medium text-fg hover:text-accent">{t.board}</Link>
      </p>
      <ul className="mt-2">
        {visiveis.map((f) => {
          const etapa = stageOf(f.status, f.fixed_in ?? '', lang);
          return (
            <li key={f.id} className="border-t border-line py-4 first:border-t-0">
              <div className="flex flex-wrap items-center gap-2 text-caption">
                <span className="font-medium uppercase tracking-wide text-muted">{f.kind === 'bug' ? t.bug : t.idea}</span>
                <span className={`rounded-full px-2.5 py-0.5 font-medium ${TOM[etapa.tone]}`}>{etapa.label}</span>
                {f.public && <span className="rounded-full border border-line px-2.5 py-0.5 text-muted">{t.public}</span>}
                <time className="text-muted" dateTime={f.created_at}>{formatDate(new Date(f.created_at), lang)}</time>
              </div>
              <Texto texto={f.message} lang={lang} />
            </li>
          );
        })}
      </ul>
      {total > 1 && (
        <nav aria-label={t.pages} className="mt-2 flex items-center justify-between gap-3 border-t border-line pt-4">
          <button type="button" onClick={() => setPagina(atual - 1)} disabled={atual === 0} className={botao}>← {t.prev}</button>
          <span aria-live="polite" className="text-small text-muted tabular-nums">{t.page(atual + 1, total)}</span>
          <button type="button" onClick={() => setPagina(atual + 1)} disabled={atual === total - 1} className={botao}>{t.next} →</button>
        </nav>
      )}
    </div>
  );
}
