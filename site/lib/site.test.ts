import { describe, it, expect } from 'vitest';
import { PAGES, pageMeta } from './site';
import sitemap from '@/app/sitemap';

describe('site', () => {
  it('pageMeta: canonical da página e imagem de compartilhamento', () => {
    const m = pageMeta('/recursos');
    expect(m.alternates.canonical).toBe('/recursos');
    expect(m.openGraph.images[0].url).toBe('/media/hero.jpg');
  });
  it('sitemap tem uma entrada por página, sem barra sobrando na home', () => {
    const urls = sitemap().map((e) => e.url);
    expect(urls).toHaveLength(PAGES.length);
    expect(urls[0].endsWith('/')).toBe(false);
  });
});
