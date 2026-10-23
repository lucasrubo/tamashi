import Link from 'next/link';
import { localized, withLang, type Lang } from '@/lib/i18n';
import { BetaBadge } from './BetaBadge';
import { LangSwitch } from './LangSwitch';

const T = localized({
  pt: { tagline: 'Tamashi · uma nova casa para o seu Windows.', privacy: 'Privacidade', lang: 'English' },
  en: { tagline: 'Tamashi · a new home for your Windows.', privacy: 'Privacy', lang: 'Português' },
});

// lang vem por prop: o admin usa o mesmo rodapé fora de [lang].
export function SiteFooter({ lang }: { lang: Lang }) {
  const t = T[lang];
  return (
    <footer className="mt-section border-t border-line">
      <div className="mx-auto flex max-w-page flex-col gap-4 px-4 py-8 text-small text-muted sm:flex-row sm:items-center sm:justify-between sm:px-6">
        <p>{t.tagline}</p>
        <div className="flex items-center gap-4">
          <Link href={withLang('/privacidade', lang)} className="hover:text-fg">{t.privacy}</Link>
          <LangSwitch className="hover:text-fg" label={t.lang} />
          <BetaBadge />
        </div>
      </div>
    </footer>
  );
}
