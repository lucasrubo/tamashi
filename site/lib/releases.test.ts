import { describe, it, expect, vi, beforeEach } from 'vitest';
import { RELEASES_QUERY, splitNotes, toRelease, fetchReleases, formatDate } from './releases';

beforeEach(() => {
  process.env.SUPABASE_URL = 'https://x.supabase.co';
  process.env.SUPABASE_PUBLISHABLE_KEY = 'sb_publishable_x';
});

describe('RELEASES_QUERY', () => {
  it('nunca pede a url do instalador', () => {
    expect(RELEASES_QUERY).toBe('select=version,notes,published_at&order=published_at.desc');
    expect(RELEASES_QUERY).not.toMatch(/url|sha256|\*/);
  });
});

describe('splitNotes', () => {
  it('vazio vira o texto padrão', () => {
    expect(splitNotes('')).toEqual(['Melhorias e correções']);
    expect(splitNotes('   \n ')).toEqual(['Melhorias e correções']);
  });
  it('quebra por linha, tira marcadores e linhas vazias', () => {
    expect(splitNotes('- Pesquisa mais rápida\n\n* Ilha em todos os monitores\n• Tema branco')).toEqual([
      'Pesquisa mais rápida', 'Ilha em todos os monitores', 'Tema branco',
    ]);
  });
  it('quebra por "; " quando é uma linha só', () => {
    expect(splitNotes('Win+K abre a Pesquisa; moldura em todos os monitores')).toEqual([
      'Win+K abre a Pesquisa', 'moldura em todos os monitores',
    ]);
  });
});

describe('toRelease / formatDate', () => {
  it('converte a linha do banco', () => {
    const r = toRelease({ version: '0.1.9', notes: 'a', published_at: '2026-10-14T12:00:00Z' });
    expect(r.version).toBe('0.1.9');
    expect(r.notes).toEqual(['a']);
    expect(formatDate(r.publishedAt)).toBe('14 de out. de 2026');
  });
});

describe('fetchReleases', () => {
  it('monta a URL com a query e a chave', async () => {
    const fetcher = vi.fn().mockResolvedValue(new Response(JSON.stringify([
      { version: '0.1.9', notes: '', published_at: '2026-10-14T12:00:00Z' },
    ])));
    const r = await fetchReleases(fetcher);
    expect(fetcher.mock.calls[0][0]).toBe(`https://x.supabase.co/rest/v1/releases?${RELEASES_QUERY}`);
    expect(fetcher.mock.calls[0][1].headers.apikey).toBe('sb_publishable_x');
    expect(r?.[0].version).toBe('0.1.9');
  });
  it('erro HTTP → null', async () => {
    expect(await fetchReleases(vi.fn().mockResolvedValue(new Response('x', { status: 500 })))).toBeNull();
  });
  it('rede caída → null', async () => {
    expect(await fetchReleases(vi.fn().mockRejectedValue(new TypeError('fetch failed')))).toBeNull();
  });
  it('sem env → null sem chamar a rede', async () => {
    delete process.env.SUPABASE_URL;
    const fetcher = vi.fn();
    expect(await fetchReleases(fetcher)).toBeNull();
    expect(fetcher).not.toHaveBeenCalled();
  });
});
