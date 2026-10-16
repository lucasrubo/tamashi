import type { MetadataRoute } from 'next';
import { PAGES, SITE_URL } from '@/lib/site';

export default function sitemap(): MetadataRoute.Sitemap {
  return PAGES.map((p) => ({
    url: `${SITE_URL}${p.path === '/' ? '' : p.path}`,
    lastModified: new Date(),
    changeFrequency: p.path === '/versoes' ? 'weekly' : 'monthly',
    priority: p.priority,
  }));
}
