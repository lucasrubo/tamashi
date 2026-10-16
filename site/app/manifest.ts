import type { MetadataRoute } from 'next';
import { SITE_DESCRIPTION, SITE_NAME } from '@/lib/site';

export default function manifest(): MetadataRoute.Manifest {
  return {
    name: SITE_NAME,
    short_name: SITE_NAME,
    description: SITE_DESCRIPTION,
    lang: 'pt-BR',
    start_url: '/',
    display: 'standalone',
    background_color: '#0e0e12',
    theme_color: '#0e0e12',
    icons: [{ src: '/icon.png', type: 'image/png', sizes: '256x256' }],
  };
}
