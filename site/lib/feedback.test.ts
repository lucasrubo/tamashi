import { describe, it, expect, vi, beforeEach } from 'vitest';
import { applyVote, compararVersoes, fetchBoard, isVoterId, maisRecentes, rank, sendVote, stageOf, toItem, type FeedbackItem } from './feedback';

beforeEach(() => {
  process.env.SUPABASE_URL = 'https://x.supabase.co';
  process.env.SUPABASE_PUBLISHABLE_KEY = 'sb_publishable_x';
});

const row = { id: 1, kind: 'ideia' as const, title: 'Tema rosa', status: 'novo', fixed_in: '', created_at: '2026-10-14T12:00:00Z', ups: 3, downs: 1, my_vote: null };
const item = (o: Partial<FeedbackItem> = {}): FeedbackItem => ({ ...toItem(row), ...o });

describe('stageOf', () => {
  it('resolvido mostra a versão', () => {
    expect(stageOf('resolvido', '0.1.12')).toEqual({ label: 'Incluído na v0.1.12', tone: 'done' });
    expect(stageOf('resolvido', 'v0.1.12').label).toBe('Incluído na v0.1.12');
    expect(stageOf('resolvido', '').label).toBe('Incluído');
  });
  it('novo e lido viram "Em análise"', () => {
    expect(stageOf('novo', '').label).toBe('Em análise');
    expect(stageOf('lido', '').label).toBe('Em análise');
    expect(stageOf('em andamento', '').tone).toBe('doing');
    expect(stageOf('rejeitado', '').tone).toBe('no');
  });
});

describe('applyVote', () => {
  it('curtir, trocar e tirar mexem só no que precisa', () => {
    const a = applyVote(item(), 1);
    expect([a.ups, a.downs, a.myVote]).toEqual([4, 1, 1]);
    const b = applyVote(a, -1);
    expect([b.ups, b.downs, b.myVote]).toEqual([3, 2, -1]);
    const c = applyVote(b, 0);
    expect([c.ups, c.downs, c.myVote]).toEqual([3, 1, 0]);
  });
});

describe('rank', () => {
  it('saldo maior primeiro, empate pelo mais novo', () => {
    const xs = [
      item({ id: 1, ups: 1, downs: 0 }),
      item({ id: 2, ups: 5, downs: 1 }),
      item({ id: 3, ups: 2, downs: 1, createdAt: new Date('2026-10-15') }),
    ];
    expect(rank(xs).map((x) => x.id)).toEqual([2, 3, 1]);
  });
});

describe('maisRecentes', () => {
  it('versão mais nova primeiro, mesma versão pelo mais novo, sem versão no fim', () => {
    const xs = [
      item({ id: 1, fixedIn: '0.9.0' }),
      item({ id: 2, fixedIn: '0.10.1' }),
      item({ id: 3, fixedIn: '' }),
      item({ id: 4, fixedIn: '0.10.1', createdAt: new Date('2026-10-20') }),
      item({ id: 5, fixedIn: '0.7.2', ups: 99 }),
    ];
    expect(maisRecentes(xs).map((x) => x.id)).toEqual([4, 2, 1, 5, 3]);
  });
  it('compara versões número a número', () => {
    expect(compararVersoes('0.10.0', '0.9.9')).toBeGreaterThan(0);
    expect(compararVersoes('1.0', '1.0.0')).toBe(0);
  });
});

describe('isVoterId', () => {
  it('só aceita uuid', () => {
    expect(isVoterId('8f14e45f-ceea-467a-9b7c-2d5f6a1b3c4d')).toBe(true);
    expect(isVoterId('abc')).toBe(false);
    expect(isVoterId(undefined)).toBe(false);
  });
});

describe('rpc', () => {
  it('fetchBoard chama feedback_board com o votante e converte', async () => {
    const f = vi.fn(async () => new Response(JSON.stringify([{ ...row, my_vote: -1 }])));
    const xs = await fetchBoard('v', f as unknown as typeof fetch);
    expect(f).toHaveBeenCalledWith('https://x.supabase.co/rest/v1/rpc/feedback_board', expect.objectContaining({ body: '{"p_voter":"v"}' }));
    expect(xs?.[0]).toMatchObject({ id: 1, myVote: -1, fixedIn: '' });
  });
  it('erro vira null / false', async () => {
    const f = vi.fn(async () => new Response('x', { status: 500 }));
    expect(await fetchBoard(null, f as unknown as typeof fetch)).toBeNull();
    expect(await sendVote(1, 'v', 1, f as unknown as typeof fetch)).toBe(false);
  });
});
