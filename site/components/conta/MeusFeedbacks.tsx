import Link from 'next/link';
import { Texto } from '@/components/FeedbackBoard';
import { stageOf, type Stage } from '@/lib/feedback';
import { formatDate } from '@/lib/releases';
import { localized, withLang, type Lang } from '@/lib/i18n';

export type MeuFeedback = { id: number; created_at: string; kind: string; message: string; status: string; fixed_in: string | null; public: boolean };

const T = localized({
  pt: {
    bug: 'Bug', idea: 'Ideia', public: 'No mural', empty: 'Você ainda não mandou feedback. No app, abra a Config e vá em Feedback.',
    board: 'Ver o mural', count: (n: number) => (n === 1 ? '1 enviado' : `${n} enviados`), shipped: (n: number) => (n === 1 ? '1 incluído' : `${n} incluídos`),
  },
  en: {
    bug: 'Bug', idea: 'Idea', public: 'On the board', empty: 'You haven’t sent any feedback yet. In the app, open Settings and go to Feedback.',
    board: 'See the board', count: (n: number) => `${n} sent`, shipped: (n: number) => `${n} shipped`,
  },
});

const TOM: Record<Stage['tone'], string> = {
  done: 'bg-accent/18 text-accent',
  doing: 'bg-fg/10 text-fg',
  waiting: 'bg-fg/6 text-muted',
  no: 'bg-danger/12 text-danger',
};

// Os feedbacks que a pessoa mandou pelo app, com o andamento de cada um.
export function MeusFeedbacks({ itens, lang }: { itens: MeuFeedback[]; lang: Lang }) {
  const t = T[lang];
  if (!itens.length) {
    return (
      <p className="text-small text-muted">
        {t.empty} <Link href={withLang('/feedback', lang)} className="font-medium text-fg hover:text-accent">{t.board}</Link>
      </p>
    );
  }
  const incluidos = itens.filter((f) => f.status === 'resolvido').length;
  return (
    <div>
      <p className="text-small text-muted">
        {t.count(itens.length)}{incluidos > 0 && ` · ${t.shipped(incluidos)}`} · <Link href={withLang('/feedback', lang)} className="font-medium text-fg hover:text-accent">{t.board}</Link>
      </p>
      <ul className="mt-2">
        {itens.map((f) => {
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
    </div>
  );
}
