import { describe, expect, it } from 'vitest';
import { isLocalizedPath, localized, prefersPortuguese, routeLocale, splitLang, withLang } from './i18n';

describe('withLang', () => {
  it('põe /en na frente e deixa o pt sem prefixo', () => {
    expect(withLang('/', 'en')).toBe('/en');
    expect(withLang('/recursos', 'en')).toBe('/en/recursos');
    expect(withLang('/recursos#apps', 'en')).toBe('/en/recursos#apps');
    expect(withLang('/conta?x=1', 'pt')).toBe('/conta?x=1');
    expect(withLang('/', 'pt')).toBe('/');
  });
});

describe('splitLang', () => {
  it('separa o idioma do caminho', () => {
    expect(splitLang('/en/conta')).toEqual({ lang: 'en', path: '/conta' });
    expect(splitLang('/en')).toEqual({ lang: 'en', path: '/' });
    expect(splitLang('/en?x=1')).toEqual({ lang: 'en', path: '/?x=1' });
    expect(splitLang('/recursos')).toEqual({ lang: 'pt', path: '/recursos' });
  });
  it('não confunde /entrar com /en', () => {
    expect(splitLang('/entrar')).toEqual({ lang: 'pt', path: '/entrar' });
  });
});

describe('prefersPortuguese', () => {
  it('olha o idioma de maior peso', () => {
    expect(prefersPortuguese('pt-BR,pt;q=0.9,en;q=0.8')).toBe(true);
    expect(prefersPortuguese('en-US,en;q=0.9,pt;q=0.8')).toBe(false);
    expect(prefersPortuguese('en;q=0.5,pt-PT;q=0.9')).toBe(true);
    expect(prefersPortuguese('es-ES')).toBe(false);
  });
  it('sem cabeçalho não decide', () => {
    expect(prefersPortuguese(null)).toBeNull();
    expect(prefersPortuguese('')).toBeNull();
    expect(prefersPortuguese('*')).toBeNull();
  });
});

describe('routeLocale', () => {
  const base = { search: '', cookie: undefined, acceptLanguage: null };
  it('/en segue como está', () => {
    expect(routeLocale({ ...base, pathname: '/en/recursos', acceptLanguage: 'pt-BR' })).toEqual({ kind: 'next', lang: 'en' });
    expect(routeLocale({ ...base, pathname: '/en', cookie: 'pt' })).toEqual({ kind: 'next', lang: 'en' });
  });
  it('/pt digitado vai para a URL sem prefixo', () => {
    expect(routeLocale({ ...base, pathname: '/pt/recursos', search: '?y=1' })).toEqual({ kind: 'redirect', to: '/recursos?y=1' });
    expect(routeLocale({ ...base, pathname: '/pt' })).toEqual({ kind: 'redirect', to: '/' });
  });
  it('navegador em outro idioma, sem cookie: vai para /en e grava o cookie', () => {
    expect(routeLocale({ ...base, pathname: '/convite/abc', search: '?y=1', acceptLanguage: 'en-US,en' }))
      .toEqual({ kind: 'redirect', to: '/en/convite/abc?y=1', setCookie: 'en' });
    expect(routeLocale({ ...base, pathname: '/', acceptLanguage: 'es' })).toEqual({ kind: 'redirect', to: '/en', setCookie: 'en' });
  });
  it('português ou sem cabeçalho: reescreve para /pt sem gravar nada', () => {
    expect(routeLocale({ ...base, pathname: '/recursos', acceptLanguage: 'pt-BR,en' })).toEqual({ kind: 'rewrite', lang: 'pt', to: '/pt/recursos' });
    expect(routeLocale({ ...base, pathname: '/' })).toEqual({ kind: 'rewrite', lang: 'pt', to: '/pt' });
  });
  it('o cookie ganha da detecção', () => {
    expect(routeLocale({ ...base, pathname: '/recursos', cookie: 'pt', acceptLanguage: 'en' })).toEqual({ kind: 'rewrite', lang: 'pt', to: '/pt/recursos' });
    expect(routeLocale({ ...base, pathname: '/recursos', cookie: 'en', acceptLanguage: 'pt-BR' })).toEqual({ kind: 'redirect', to: '/en/recursos' });
  });
});

describe('isLocalizedPath', () => {
  it('admin, auth, api, baixar e arquivos ficam de fora', () => {
    for (const p of ['/admin', '/admin/backlog', '/auth/callback', '/api/eu', '/baixar', '/llms.txt', '/sitemap.xml'])
      expect(isLocalizedPath(p)).toBe(false);
    for (const p of ['/', '/recursos', '/conta', '/app/conectar', '/convite/abc', '/en', '/en/conta', '/administracao'])
      expect(isLocalizedPath(p)).toBe(true);
  });
});

describe('localized', () => {
  it('devolve os dois idiomas', () => {
    expect(localized({ pt: { a: 'oi' }, en: { a: 'hi' } }).en.a).toBe('hi');
  });
});
