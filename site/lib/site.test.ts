import { describe, it, expect } from 'vitest';
import { pages, pageMeta } from './site';
import sitemap from '@/app/sitemap';

describe('site', () => {
  it('pageMeta: canonical da página e imagem de compartilhamento', () => {
    const m = pageMeta('/recursos', 'pt');
    expect(m.alternates.canonical).toBe('/recursos');
    expect(m.openGraph.images[0].url).toBe('/media/hero.jpg');
    expect(m.openGraph.locale).toBe('pt_BR');
  });
  it('pageMeta em inglês: canonical em /en e hreflang das duas versões', () => {
    const m = pageMeta('/recursos', 'en');
    expect(m.alternates.canonical).toBe('/en/recursos');
    expect(m.alternates.languages).toEqual({ 'pt-BR': '/recursos', en: '/en/recursos', 'x-default': '/recursos' });
    expect(m.openGraph.locale).toBe('en_US');
    expect(m.title).toBe('Features');
    expect(m.openGraph.images[0].url).toBe('/media/hero-en.jpg');
  });
  it('sitemap tem uma entrada por página em cada idioma, sem barra sobrando na home', () => {
    const urls = sitemap().map((e) => e.url);
    expect(urls).toHaveLength(pages('pt').length * 2);
    expect(urls[0].endsWith('/')).toBe(false);
    expect(urls.some((u) => u.endsWith('/en'))).toBe(true);
    expect(urls.some((u) => u.endsWith('/en/recursos'))).toBe(true);
  });
});
