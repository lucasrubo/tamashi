import Link from 'next/link';
import { localized, withLang } from '@/lib/i18n';
import { getLang } from '@/lib/i18n-server';

const T = localized({
  pt: { title: 'Página não encontrada', text: 'Esse endereço não existe (ou mudou de lugar).', back: 'Voltar para o início' },
  en: { title: 'Page not found', text: 'This address doesn’t exist (or it moved).', back: 'Back to the home page' },
});

export default async function NotFound() {
  const lang = await getLang();
  const t = T[lang];
  return (
    <div className="mx-auto box-content max-w-text px-4 pt-block sm:px-6">
      <h1 className="text-headline font-semibold tracking-tight">{t.title}</h1>
      <p className="mt-4 text-lead text-muted">{t.text}</p>
      <Link href={withLang('/', lang)} className="mt-8 inline-block rounded-full bg-accent px-5 py-2.5 text-small font-medium text-bg">{t.back}</Link>
    </div>
  );
}
