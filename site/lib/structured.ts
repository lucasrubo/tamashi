import { FAQ } from '@/content/faq';
import { RECURSOS } from '@/content/recursos';
import { SITE_DESCRIPTION, SITE_NAME, SITE_URL } from '@/lib/site';

export function homeStructuredData(latestVersion?: string) {
  return {
    '@context': 'https://schema.org',
    '@graph': [
      {
        '@type': 'WebSite',
        '@id': `${SITE_URL}/#site`,
        url: SITE_URL,
        name: SITE_NAME,
        inLanguage: 'pt-BR',
        description: SITE_DESCRIPTION,
      },
      {
        '@type': 'SoftwareApplication',
        '@id': `${SITE_URL}/#app`,
        name: SITE_NAME,
        url: SITE_URL,
        description: SITE_DESCRIPTION,
        applicationCategory: 'UtilitiesApplication',
        operatingSystem: 'Windows 11',
        inLanguage: 'pt-BR',
        image: `${SITE_URL}/media/hero.jpg`,
        screenshot: `${SITE_URL}/media/hero.jpg`,
        ...(latestVersion ? { softwareVersion: latestVersion } : {}),
        featureList: RECURSOS.map((r) => r.title),
      },
      {
        '@type': 'FAQPage',
        '@id': `${SITE_URL}/#faq`,
        mainEntity: FAQ.map((f) => ({ '@type': 'Question', name: f.q, acceptedAnswer: { '@type': 'Answer', text: f.a } })),
      },
    ],
  };
}
