'use client';
import { usePathname } from 'next/navigation';
import { useLang } from '@/lib/i18n-client';
import { LANG_COOKIE, LANG_COOKIE_MAX_AGE, LANG_NAME, splitLang, withLang, type Lang } from '@/lib/i18n';

// Bandeira do idioma de destino, em SVG: no Windows o emoji de bandeira vira só as letras.
function Bandeira({ lang }: { lang: Lang }) {
  return lang === 'pt' ? (
    <svg viewBox="0 0 20 14" className="h-3 w-[1.1rem] shrink-0 rounded-[2px]" aria-hidden>
      <rect width="20" height="14" fill="#009c3b" />
      <path d="M10 1.6 18.2 7 10 12.4 1.8 7Z" fill="#ffdf00" />
      <circle cx="10" cy="7" r="3.1" fill="#002776" />
      <path d="M7.1 6.3c2-.5 4-.2 5.8.9" stroke="#fff" strokeWidth=".55" fill="none" />
    </svg>
  ) : (
    <svg viewBox="0 0 20 14" className="h-3 w-[1.1rem] shrink-0 rounded-[2px]" aria-hidden>
      <rect width="20" height="14" fill="#fff" />
      {Array.from({ length: 7 }, (_, i) => <rect key={i} y={i * 2} width="20" height="1.08" fill="#b22234" />)}
      <rect width="8.6" height="7.5" fill="#3c3b6e" />
    </svg>
  );
}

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
      {label ?? (
        <span className="inline-flex items-center gap-1.5">
          <Bandeira lang={outro} />
          {outro.toUpperCase()}
        </span>
      )}
    </a>
  );
}
