import { FAQ } from '@/content/faq';
import { RECURSOS } from '@/content/recursos';
import { HTML_LANG, withLang, type Lang } from '@/lib/i18n';
import { PRECO } from '@/lib/compra';
import { DESCRIPTION, SITE_NAME, SITE_URL, absoluteUrl, heroPoster } from '@/lib/site';

export function homeStructuredData(lang: Lang, latestVersion?: string) {
  const url = absoluteUrl(withLang('/', lang));
  return {
    '@context': 'https://schema.org',
    '@graph': [
      {
        '@type': 'WebSite',
        '@id': `${SITE_URL}/#site`,
        url: SITE_URL,
        name: SITE_NAME,
        inLanguage: ['pt-BR', 'en'],
        description: DESCRIPTION[lang],
      },
      {
        '@type': 'SoftwareApplication',
        '@id': `${SITE_URL}/#app`,
        name: SITE_NAME,
        url,
        description: DESCRIPTION[lang],
        applicationCategory: 'UtilitiesApplication',
        operatingSystem: 'Windows 11',
        inLanguage: HTML_LANG[lang],
        image: `${SITE_URL}${heroPoster(lang)}`,
        screenshot: `${SITE_URL}${heroPoster(lang)}`,
        ...(latestVersion ? { softwareVersion: latestVersion } : {}),
        featureList: RECURSOS[lang].map((r) => r.title),
        offers: { '@type': 'Offer', price: (PRECO.valor / 100).toFixed(2), priceCurrency: PRECO.moeda.toUpperCase(), url: `${url}#preco` },
      },
      {
        '@type': 'FAQPage',
        '@id': `${url}#faq`,
        inLanguage: HTML_LANG[lang],
        mainEntity: FAQ[lang].map((f) => ({ '@type': 'Question', name: f.q, acceptedAnswer: { '@type': 'Answer', text: f.a } })),
      },
    ],
  };
}
