// Idiomas do site: pt-BR sem prefixo na URL, inglês em /en. Nas rotas o pt
// vira /pt por dentro (o proxy reescreve), mas a URL que a pessoa vê não muda.
export const LANGS = ['pt', 'en'] as const;
export type Lang = (typeof LANGS)[number];
export const DEFAULT_LANG: Lang = 'pt';
export const LANG_COOKIE = 'lang';
export const LANG_COOKIE_MAX_AGE = 60 * 60 * 24 * 365;
export const LANG_HEADER = 'x-lang';

export const HTML_LANG: Record<Lang, string> = { pt: 'pt-BR', en: 'en' };
export const OG_LOCALE: Record<Lang, string> = { pt: 'pt_BR', en: 'en_US' };
export const LANG_NAME: Record<Lang, string> = { pt: 'Português', en: 'English' };

export function isLang(s: unknown): s is Lang {
  return typeof s === 'string' && (LANGS as readonly string[]).includes(s);
}

// Textos nos dois idiomas, junto de quem usa. O en tem de ter o mesmo formato do pt.
export function localized<T>(t: { pt: T; en: NoInfer<T> }): Record<Lang, T> {
  return t;
}

// Caminho interno no idioma pedido: '/recursos' → '/en/recursos'; pt fica igual.
export function withLang(path: string, lang: Lang): string {
  if (lang === DEFAULT_LANG) return path;
  return path === '/' || /^\/[?#]/.test(path) ? `/${lang}${path.slice(1)}` : `/${lang}${path}`;
}

// O contrário: '/en/conta' → { en, '/conta' }. '/entrar' continua pt.
export function splitLang(pathname: string): { lang: Lang; path: string } {
  const m = /^\/(en)(?=$|[/?#])(.*)$/.exec(pathname);
  if (!m) return { lang: DEFAULT_LANG, path: pathname };
  const rest = m[2];
  return { lang: 'en', path: rest === '' || /^[?#]/.test(rest) ? `/${rest}` : rest };
}

// O idioma de maior peso no Accept-Language é português? null = cabeçalho ausente ou só '*'.
export function prefersPortuguese(acceptLanguage: string | null | undefined): boolean | null {
  if (!acceptLanguage) return null;
  let best: { tag: string; q: number } | null = null;
  for (const part of acceptLanguage.split(',')) {
    const [rawTag, ...params] = part.trim().split(';');
    const tag = rawTag.trim().toLowerCase();
    if (!tag || tag === '*') continue;
    const qParam = params.map((p) => p.trim()).find((p) => p.startsWith('q='));
    const q = qParam ? Number(qParam.slice(2)) : 1;
    if (!Number.isFinite(q) || q <= 0) continue;
    if (!best || q > best.q) best = { tag, q };
  }
  if (!best) return null;
  return best.tag === 'pt' || best.tag.startsWith('pt-');
}

// Fora de [lang]: admin (só pt-BR), rotas de API e arquivos de metadados.
const UNLOCALIZED = ['/admin', '/auth', '/api', '/baixar', '/comprar', '/doar', '/llms.txt', '/sitemap.xml', '/robots.txt', '/manifest.webmanifest'];

export function isLocalizedPath(pathname: string): boolean {
  return !UNLOCALIZED.some((p) => pathname === p || pathname.startsWith(`${p}/`));
}

export type LocaleRoute =
  | { kind: 'next'; lang: Lang }
  | { kind: 'rewrite'; lang: Lang; to: string }
  | { kind: 'redirect'; to: string; setCookie?: Lang };

// O que o proxy faz com uma página. O cookie (escolha da pessoa) ganha da detecção,
// e uma URL com /en nunca é redirecionada.
export function routeLocale(r: { pathname: string; search: string; cookie: string | undefined; acceptLanguage: string | null }): LocaleRoute {
  const { pathname, search } = r;
  if (pathname === '/en' || pathname.startsWith('/en/')) return { kind: 'next', lang: 'en' };
  if (pathname === '/pt' || pathname.startsWith('/pt/')) return { kind: 'redirect', to: `${pathname.slice(3) || '/'}${search}` };

  const escolhido = isLang(r.cookie) ? r.cookie : null;
  if (escolhido === 'en') return { kind: 'redirect', to: `${withLang(pathname, 'en')}${search}` };
  if (!escolhido && prefersPortuguese(r.acceptLanguage) === false) {
    return { kind: 'redirect', to: `${withLang(pathname, 'en')}${search}`, setCookie: 'en' };
  }
  return { kind: 'rewrite', lang: 'pt', to: pathname === '/' ? '/pt' : `/pt${pathname}` };
}
