import { NextResponse, type NextRequest } from 'next/server';
import { DEFAULT_LANG, LANG_COOKIE, LANG_COOKIE_MAX_AGE, LANG_HEADER, isLocalizedPath, routeLocale, type Lang } from '@/lib/i18n';

// Escolhe o idioma: reescreve /x para /pt/x, ou manda para /en.
export function proxy(request: NextRequest) {
  const { pathname, search } = request.nextUrl;
  let lang: Lang = DEFAULT_LANG;
  let rewriteTo: string | null = null;

  if (isLocalizedPath(pathname)) {
    const route = routeLocale({
      pathname, search,
      cookie: request.cookies.get(LANG_COOKIE)?.value,
      // Só GET decide pela detecção: um POST (server action) fica na página em que está.
      acceptLanguage: request.method === 'GET' || request.method === 'HEAD' ? request.headers.get('accept-language') : null,
    });
    if (route.kind === 'redirect') {
      // /pt/... digitado é permanente (a URL certa é sem prefixo); ir para /en depende da pessoa.
      const permanente = pathname === '/pt' || pathname.startsWith('/pt/');
      const res = NextResponse.redirect(new URL(route.to, request.url), permanente ? 308 : 307);
      if (route.setCookie) res.cookies.set(LANG_COOKIE, route.setCookie, { maxAge: LANG_COOKIE_MAX_AGE, sameSite: 'lax', path: '/' });
      return res;
    }
    lang = route.lang;
    if (route.kind === 'rewrite') rewriteTo = route.to;
  }

  const requestHeaders = new Headers(request.headers);
  if (isLocalizedPath(pathname)) requestHeaders.set(LANG_HEADER, lang);
  if (!rewriteTo) return NextResponse.next({ request: { headers: requestHeaders } });
  const to = request.nextUrl.clone();
  to.pathname = rewriteTo;
  return NextResponse.rewrite(to, { request: { headers: requestHeaders } });
}

export const config = {
  // Só páginas e rotas: fora estáticos, imagens, mídia e arquivos de metadados.
  matcher: ['/((?!_next/static|_next/image|media/|favicon|icon\\.png|soul\\.png|robots\\.txt|sitemap\\.xml|llms\\.txt|manifest\\.webmanifest).*)'],
};
