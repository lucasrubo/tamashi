import type { MetadataRoute } from 'next';
import { LANGS, withLang } from '@/lib/i18n';
import { absoluteUrl, languageAlternates, pages } from '@/lib/site';

// Uma entrada por página em cada idioma, cada uma apontando as duas versões.
export default function sitemap(): MetadataRoute.Sitemap {
  return LANGS.flatMap((lang) => pages(lang).map((p) => ({
    url: absoluteUrl(withLang(p.path, lang)),
    lastModified: new Date(),
    changeFrequency: p.path === '/versoes' ? 'weekly' as const : 'monthly' as const,
    priority: p.priority,
    alternates: { languages: Object.fromEntries(Object.entries(languageAlternates(p.path)).map(([k, v]) => [k, absoluteUrl(v)])) },
  })));
}
