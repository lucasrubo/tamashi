import { lang as rootLang } from 'next/root-params';
import { notFound } from 'next/navigation';
import { isLang, type Lang } from './i18n';

// Idioma da página em Server Components (o segmento [lang] da rota).
export async function getLang(): Promise<Lang> {
  const l = await rootLang();
  if (!isLang(l)) notFound();
  return l;
}
