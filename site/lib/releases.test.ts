import { describe, it, expect, vi } from 'vitest';
import { ANTIGAS, RELEASES_API, splitNotes, toRelease, fetchReleases, formatDate, releasesNosUltimosDias } from './releases';

const github = (extra: Record<string, unknown> = {}) => ({
  tag_name: 'v9.9.9', body: 'a\nb', published_at: '2026-10-14T12:00:00Z', draft: false, prerelease: false, ...extra,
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
  it('converte o Release do GitHub', () => {
    const r = toRelease(github());
    expect(r.version).toBe('9.9.9');
    expect(r.notes).toEqual(['a', 'b']);
    expect(formatDate(r.publishedAt)).toBe('14 de out. de 2026');
  });
});

describe('fetchReleases', () => {
  it('junta as do GitHub com as antigas, sem rascunho, prévia nem repetida', async () => {
    const fetcher = vi.fn().mockResolvedValue(new Response(JSON.stringify([
      github(), github({ tag_name: 'v9.9.8', draft: true }), github({ tag_name: 'v9.9.7', prerelease: true }),
      github({ tag_name: `v${ANTIGAS[0].version}` }),
    ])));
    const versoes = (await fetchReleases(fetcher)).map((r) => r.version);
    expect(fetcher.mock.calls[0][0]).toBe(RELEASES_API);
    expect(versoes).toEqual(['9.9.9', ...ANTIGAS.map((r) => r.version)]);
  });
  it('GitHub fora do ar ou sem resposta: só as antigas', async () => {
    expect(await fetchReleases(vi.fn().mockResolvedValue(new Response('x', { status: 403 })))).toBe(ANTIGAS);
    expect(await fetchReleases(vi.fn().mockRejectedValue(new TypeError('fetch failed')))).toBe(ANTIGAS);
  });
});

describe('releasesNosUltimosDias', () => {
  const at = (iso: string) => ({ version: iso, notes: [], publishedAt: new Date(iso) });
  const agora = new Date('2026-10-21T12:00:00Z');
  it('conta só as versões dentro da janela', () => {
    const lista = [at('2026-10-20T12:00:00Z'), at('2026-09-22T12:00:00Z'), at('2026-09-21T11:00:00Z')];
    expect(releasesNosUltimosDias(lista, 30, agora)).toBe(2);
  });
  it('ignora versões com data no futuro', () => {
    expect(releasesNosUltimosDias([at('2026-10-22T12:00:00Z')], 30, agora)).toBe(0);
  });
});
