import { cookies, headers } from 'next/headers';
import { DEFAULT_LANG, LANG_COOKIE, LANG_HEADER, isLang, type Lang } from './i18n';

// Server actions e route handlers não têm o segmento: o proxy manda o idioma
// da página em x-lang; sem ele, vale o cookie da escolha e, por fim, pt.
export async function requestLang(): Promise<Lang> {
  const h = (await headers()).get(LANG_HEADER);
  if (isLang(h)) return h;
  const c = (await cookies()).get(LANG_COOKIE)?.value;
  return isLang(c) ? c : DEFAULT_LANG;
}
