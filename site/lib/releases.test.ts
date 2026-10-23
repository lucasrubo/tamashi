import { describe, it, expect, vi, beforeEach } from 'vitest';
import { RELEASES_QUERY, splitNotes, toRelease, fetchReleases, formatDate, releasesNosUltimosDias } from './releases';

beforeEach(() => {
  process.env.SUPABASE_URL = 'https://x.supabase.co';
  process.env.SUPABASE_PUBLISHABLE_KEY = 'sb_publishable_x';
});

describe('RELEASES_QUERY', () => {
  it('nunca pede a url do instalador', () => {
    expect(RELEASES_QUERY).toBe(
      'select=version,notes,published_at,release_media(path,kind,legenda,item)&order=published_at.desc&release_media.order=posicao.asc,id.asc',
    );
    expect(RELEASES_QUERY).not.toMatch(/url|sha256|\*/);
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
    expect(r.media).toEqual([]);
  });
  it('mídia na ordem do banco, com a URL pública do bucket', () => {
    const r = toRelease({
      version: '0.5.0', notes: 'a\nb', published_at: '2026-10-21T12:00:00Z',
      release_media: [
        { path: '7/a.png', kind: 'imagem', legenda: '', item: null },
        { path: '7/b.mp4', kind: 'video', legenda: 'Vídeo', item: 2 },
      ],
    }, 'https://x.supabase.co');
    expect(r.media).toEqual([
      { src: 'https://x.supabase.co/storage/v1/object/public/release-media/7/a.png', kind: 'imagem', legenda: '', item: null },
      { src: 'https://x.supabase.co/storage/v1/object/public/release-media/7/b.mp4', kind: 'video', legenda: 'Vídeo', item: 2 },
    ]);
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
    expect(r?.[0].media).toEqual([]);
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

describe('releasesNosUltimosDias', () => {
  const at = (iso: string) => ({ version: iso, notes: [], publishedAt: new Date(iso), media: [] });
  const agora = new Date('2026-10-21T12:00:00Z');
  it('conta só as versões dentro da janela', () => {
    const lista = [at('2026-10-20T12:00:00Z'), at('2026-09-22T12:00:00Z'), at('2026-09-21T11:00:00Z')];
    expect(releasesNosUltimosDias(lista, 30, agora)).toBe(2);
  });
  it('ignora versões com data no futuro', () => {
    expect(releasesNosUltimosDias([at('2026-10-22T12:00:00Z')], 30, agora)).toBe(0);
  });
});
