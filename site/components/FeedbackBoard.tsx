'use client';
import { useEffect, useRef, useState, useTransition } from 'react';
import { voteFeedback } from '@/app/actions';
import { applyVote, maisRecentes, stageOf, type FeedbackItem, type Stage, type Vote } from '@/lib/feedback';
import { formatDate } from '@/lib/releases';
import { useLang } from '@/lib/i18n-client';
import { localized, type Lang } from '@/lib/i18n';

type Filter = 'todos' | 'ideia' | 'bug' | 'incluidos';
const FILTERS: Filter[] = ['todos', 'ideia', 'bug', 'incluidos'];

const T = localized({
  pt: {
    filters: { todos: 'Todos', ideia: 'Ideias', bug: 'Bugs', incluidos: 'Já incluídos' } as Record<Filter, string>,
    filter: 'Filtrar', bug: 'Bug', idea: 'Ideia', vote: 'Votar', up: 'Curtir', down: 'Não curtir',
    voteError: 'Não deu para registrar o voto. Tenta de novo?', empty: 'Nada por aqui ainda.', more: 'Ver mais', less: 'Ver menos',
  },
  en: {
    filters: { todos: 'All', ideia: 'Ideas', bug: 'Bugs', incluidos: 'Already shipped' },
    filter: 'Filter', bug: 'Bug', idea: 'Idea', vote: 'Vote', up: 'Upvote', down: 'Downvote',
    voteError: 'Couldn\u2019t record your vote. Try again?', empty: 'Nothing here yet.', more: 'See more', less: 'See less',
  },
});

const TONE: Record<Stage['tone'], string> = {
  done: 'bg-accent/18 text-accent',
  doing: 'bg-fg/10 text-fg',
  waiting: 'bg-fg/6 text-muted',
  no: 'bg-danger/12 text-danger',
};

function Thumb({ down }: { down?: boolean }) {
  return (
    <svg aria-hidden viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"
      className={down ? 'rotate-180' : undefined}>
      <path d="M7 10v11H4a1 1 0 0 1-1-1v-9a1 1 0 0 1 1-1h3Zm0 0 4-8a3 3 0 0 1 3 3v4h5.5a2 2 0 0 1 2 2.3l-1.4 8A2 2 0 0 1 18.1 21H7" />
    </svg>
  );
}

// Texto longo corta em 3 linhas; "Ver mais" só aparece quando passa disso de verdade.
export function Texto({ texto, lang }: { texto: string; lang: Lang }) {
  const t = T[lang];
  const ref = useRef<HTMLParagraphElement>(null);
  const [aberto, setAberto] = useState(false);
  const [corta, setCorta] = useState(false);

  useEffect(() => {
    const p = ref.current;
    if (!p || aberto) return;
    const medir = () => setCorta(p.scrollHeight > p.clientHeight + 1);
    medir();
    const ro = new ResizeObserver(medir);
    ro.observe(p);
    return () => ro.disconnect();
  }, [aberto, texto]);

  return (
    <div className="mt-2">
      <p ref={ref} className={`whitespace-pre-line break-words ${aberto ? '' : 'line-clamp-3'}`}>{texto}</p>
      {(corta || aberto) && (
        <button type="button" onClick={() => setAberto((a) => !a)} aria-expanded={aberto}
          className="mt-1 text-small font-medium text-accent hover:underline">
          {aberto ? t.less : t.more}
        </button>
      )}
    </div>
  );
}

function Card({ item, onVote, lang }: { item: FeedbackItem; onVote: (v: Vote) => void; lang: Lang }) {
  const t = T[lang];
  const stage = stageOf(item.status, item.fixedIn, lang);
  const btn = (on: boolean) =>
    `flex items-center gap-1.5 rounded-full px-3 py-1.5 text-small tabular-nums transition-colors ${on ? 'bg-accent text-bg' : 'text-muted hover:bg-fg/6 hover:text-fg'}`;

  return (
    <li className="border-t border-line py-6">
      <article className="flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between sm:gap-6">
        <div className="min-w-0">
          <div className="flex flex-wrap items-center gap-2 text-caption">
            <span className="font-medium uppercase tracking-wide text-muted">{item.kind === 'bug' ? t.bug : t.idea}</span>
            <span className={`rounded-full px-2.5 py-0.5 font-medium ${TONE[stage.tone]}`}>{stage.label}</span>
            <time className="text-muted" dateTime={item.createdAt.toISOString()}>{formatDate(item.createdAt, lang)}</time>
          </div>
          <Texto texto={item.title} lang={lang} />
        </div>
        <div className="flex shrink-0 gap-1" role="group" aria-label={t.vote}>
          <button type="button" aria-pressed={item.myVote === 1} aria-label={`${t.up} (${item.ups})`}
            onClick={() => onVote(item.myVote === 1 ? 0 : 1)} className={btn(item.myVote === 1)}>
            <Thumb /> {item.ups}
          </button>
          <button type="button" aria-pressed={item.myVote === -1} aria-label={`${t.down} (${item.downs})`}
            onClick={() => onVote(item.myVote === -1 ? 0 : -1)} className={btn(item.myVote === -1)}>
            <Thumb down /> {item.downs}
          </button>
        </div>
      </article>
    </li>
  );
}

export function FeedbackBoard({ items: initial }: { items: FeedbackItem[] }) {
  const lang = useLang();
  const t = T[lang];
  const [items, setItems] = useState(initial);
  const [filter, setFilter] = useState<Filter>('todos');
  const [error, setError] = useState('');
  const [, startTransition] = useTransition();

  // O voto aparece na hora; se o servidor recusar, volta como estava.
  const vote = (item: FeedbackItem, next: Vote) => {
    setError('');
    setItems((xs) => xs.map((x) => (x.id === item.id ? applyVote(x, next) : x)));
    startTransition(async () => {
      if (await voteFeedback(item.id, next)) return;
      setItems((xs) => xs.map((x) => (x.id === item.id ? item : x)));
      setError(t.voteError);
    });
  };

  // O que já entrou fica só em "Já incluídos", do mais recente para o mais antigo; os outros
  // filtros mostram o que está em aberto, na ordem dos votos.
  const shown = filter === 'incluidos'
    ? maisRecentes(items.filter((x) => x.status === 'resolvido'))
    : items.filter((x) => x.status !== 'resolvido' && (filter === 'todos' || x.kind === filter));

  return (
    <section className="mt-block max-w-text">
      <div role="tablist" aria-label={t.filter} className="flex flex-wrap gap-1.5 text-small">
        {FILTERS.map((f) => (
          <button key={f} type="button" role="tab" aria-selected={filter === f} onClick={() => setFilter(f)}
            className={`rounded-full px-3 py-1 transition-colors ${filter === f ? 'bg-accent/18 font-semibold text-accent' : 'text-muted hover:bg-fg/6 hover:text-fg'}`}>
            {t.filters[f]}
          </button>
        ))}
      </div>
      <p aria-live="polite" className="mt-3 min-h-5 text-small text-danger">{error}</p>
      {shown.length === 0 ? (
        <p className="border-t border-line pt-6 text-muted">{t.empty}</p>
      ) : (
        <ul className="mt-2">
          {shown.map((x) => <Card key={x.id} item={x} lang={lang} onVote={(v) => vote(x, v)} />)}
        </ul>
      )}
    </section>
  );
}
