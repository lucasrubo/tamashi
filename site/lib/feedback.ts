import { supabaseEnv, restHeaders } from './supabase';
import { localized, type Lang } from './i18n';

export type Vote = -1 | 0 | 1;
export type FeedbackItem = {
  id: number;
  kind: 'bug' | 'ideia';
  title: string;
  status: string;
  fixedIn: string;
  createdAt: Date;
  ups: number;
  downs: number;
  myVote: Vote;
};
type Row = {
  id: number; kind: 'bug' | 'ideia'; title: string; status: string; fixed_in: string;
  created_at: string; ups: number; downs: number; my_vote: number | null;
};

// Cookie com o id anônimo de quem vota: um voto por pessoa por feedback.
export const VOTER_COOKIE = 'tamashi_voter';
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
export const isVoterId = (v: string | undefined): v is string => !!v && UUID.test(v);

export type Stage = { label: string; tone: 'done' | 'doing' | 'waiting' | 'no' };

const STAGE = localized({
  pt: { doneIn: (v: string) => `Incluído na v${v}`, done: 'Incluído', doing: 'Em andamento', no: 'Não vai entrar', waiting: 'Em análise' },
  en: { doneIn: (v: string) => `Shipped in v${v}`, done: 'Shipped', doing: 'In progress', no: 'Won\u2019t be added', waiting: 'Under review' },
});

// O status interno vira algo que a comunidade entende.
export function stageOf(status: string, fixedIn: string, lang: Lang = 'pt'): Stage {
  const t = STAGE[lang];
  switch (status) {
    case 'resolvido': return { label: fixedIn ? t.doneIn(fixedIn.replace(/^v/i, '')) : t.done, tone: 'done' };
    case 'em andamento': return { label: t.doing, tone: 'doing' };
    case 'rejeitado': return { label: t.no, tone: 'no' };
    default: return { label: t.waiting, tone: 'waiting' };
  }
}

export function toItem(r: Row): FeedbackItem {
  const v = r.my_vote ?? 0;
  return {
    id: r.id, kind: r.kind, title: r.title, status: r.status, fixedIn: r.fixed_in,
    createdAt: new Date(r.created_at), ups: r.ups, downs: r.downs,
    myVote: v > 0 ? 1 : v < 0 ? -1 : 0,
  };
}

// Mais curtido primeiro (saldo), empate pelo mais novo.
export function rank(items: FeedbackItem[]): FeedbackItem[] {
  return [...items].sort((a, b) => (b.ups - b.downs) - (a.ups - a.downs) || +b.createdAt - +a.createdAt);
}

// Compara versões "0.7.2" número a número (texto puro erraria "0.10" < "0.9").
function versao(v: string): number[] {
  return v.split('.').map((n) => Number.parseInt(n, 10) || 0);
}
export function compararVersoes(a: string, b: string): number {
  const x = versao(a), y = versao(b);
  for (let i = 0; i < Math.max(x.length, y.length); i++) {
    const d = (x[i] ?? 0) - (y[i] ?? 0);
    if (d) return d;
  }
  return 0;
}

// "Já incluídos": o que entrou na versão mais nova primeiro; sem versão vai para o fim.
export function maisRecentes(items: FeedbackItem[]): FeedbackItem[] {
  return [...items].sort((a, b) =>
    (!a.fixedIn ? 1 : 0) - (!b.fixedIn ? 1 : 0) || compararVersoes(b.fixedIn, a.fixedIn) || +b.createdAt - +a.createdAt);
}

// Aplica um voto na contagem local (para a tela responder na hora).
export function applyVote(item: FeedbackItem, next: Vote): FeedbackItem {
  const ups = item.ups - (item.myVote === 1 ? 1 : 0) + (next === 1 ? 1 : 0);
  const downs = item.downs - (item.myVote === -1 ? 1 : 0) + (next === -1 ? 1 : 0);
  return { ...item, ups, downs, myVote: next };
}

async function rpc(fn: string, body: unknown, fetcher: typeof fetch): Promise<Response> {
  const env = supabaseEnv();
  if (!env) throw new Error('SUPABASE_URL/SUPABASE_PUBLISHABLE_KEY ausentes');
  return fetcher(`${env.url}/rest/v1/rpc/${fn}`, {
    method: 'POST', headers: restHeaders(env.key), body: JSON.stringify(body), cache: 'no-store',
  });
}

export async function fetchBoard(voter: string | null, fetcher: typeof fetch = fetch): Promise<FeedbackItem[] | null> {
  try {
    const res = await rpc('feedback_board', { p_voter: voter }, fetcher);
    if (!res.ok) return null;
    return rank(((await res.json()) as Row[]).map(toItem));
  } catch {
    return null;
  }
}

export async function sendVote(id: number, voter: string, value: Vote, fetcher: typeof fetch = fetch): Promise<boolean> {
  try {
    const res = await rpc('feedback_vote', { p_id: id, p_voter: voter, p_value: value }, fetcher);
    return res.ok;
  } catch {
    return false;
  }
}
