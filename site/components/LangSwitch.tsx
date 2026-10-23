'use client';
import { usePathname } from 'next/navigation';
import { useLang } from '@/lib/i18n-client';
import { LANG_COOKIE, LANG_COOKIE_MAX_AGE, LANG_NAME, splitLang, withLang, type Lang } from '@/lib/i18n';

// Troca para a mesma página no outro idioma. O cookie é gravado antes de navegar:
// sem ele, o proxy mandaria quem escolheu pt de volta para /en.
// label: texto do link (o padrão é a sigla do outro idioma, como no menu).
export function LangSwitch({ className = '', label }: { className?: string; label?: string }) {
  const lang = useLang();
  const pathname = usePathname();
  const outro: Lang = lang === 'pt' ? 'en' : 'pt';
  const href = withLang(splitLang(pathname).path, outro);
  // O admin é só em pt-BR.
  if (pathname === '/admin' || pathname.startsWith('/admin/')) return null;

  return (
    <a
      href={href}
      hrefLang={outro === 'pt' ? 'pt-BR' : 'en'}
      lang={outro === 'pt' ? 'pt-BR' : 'en'}
      title={label ? undefined : LANG_NAME[outro]}
      aria-label={outro === 'pt' ? 'Ver em português' : 'View in English'}
      onClick={(e) => {
        document.cookie = `${LANG_COOKIE}=${outro}; max-age=${LANG_COOKIE_MAX_AGE}; path=/; samesite=lax`;
        e.preventDefault();
        window.location.assign(href + window.location.search + window.location.hash);
      }}
      className={className}
    >
      {label ?? outro.toUpperCase()}
    </a>
  );
}
