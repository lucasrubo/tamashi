import type { Metadata } from 'next';
import { HTML_LANG, LANGS, OG_LOCALE, localized, withLang, type Lang } from './i18n';

// Dados do site usados em metadados, sitemap, robots e llms.txt.
// SITE_URL sobrescreve; na Vercel vale o domínio de produção do projeto.
function siteUrl(): string {
  const raw = process.env.SITE_URL ?? (process.env.VERCEL_PROJECT_PRODUCTION_URL ? `https://${process.env.VERCEL_PROJECT_PRODUCTION_URL}` : 'http://localhost:3000');
  return raw.replace(/\/+$/, '');
}

export const SITE_URL = siteUrl();
export const SITE_NAME = 'Tamashi';

export const REPO = 'lucasrubo/tamashi';
export const REPO_URL = `https://github.com/${REPO}`;
export const ISSUES_URL = `${REPO_URL}/issues`;
export const DOWNLOAD_URL = `${REPO_URL}/releases/latest/download/Tamashi-Setup.exe`;

export const TAGLINE = localized({
  pt: 'A barra do Windows virou uma ilha viva',
  en: 'The Windows taskbar, turned into a living island',
});
export const DESCRIPTION = localized({
  pt: 'Tamashi troca a barra de tarefas do Windows 11 por uma ilha que abre quando você precisa: apps, pesquisa, controles, mídia e notificações, com animação de verdade. Grátis e de código aberto.',
  en: 'Tamashi swaps the Windows 11 taskbar for an island that opens when you need it: apps, search, controls, media and notifications, with real animation. Free and open source.',
});
export const SITE_TAGLINE = TAGLINE.pt;
export const SITE_DESCRIPTION = DESCRIPTION.pt;

const KEYWORDS = localized({
  pt: ['Tamashi', 'barra de tarefas', 'Windows 11', 'dynamic island', 'ilha dinâmica', 'personalizar Windows', 'launcher', 'atalhos de teclado'],
  en: ['Tamashi', 'taskbar', 'Windows 11', 'dynamic island', 'taskbar replacement', 'customize Windows', 'launcher', 'keyboard shortcuts'],
});

// Páginas públicas, na ordem do menu. Usadas no sitemap e no llms.txt.
const PAGE_LIST = [
  { path: '/', priority: 1 },
  { path: '/recursos', priority: 0.9 },
  { path: '/atalhos', priority: 0.8 },
  { path: '/versoes', priority: 0.6 },
  { path: '/apoiar', priority: 0.5 },
  { path: '/privacidade', priority: 0.3 },
] as const;

export type PagePath = (typeof PAGE_LIST)[number]['path'];
type PageText = Record<PagePath, { title: string; description: string }>;

const PAGE_TEXT = localized<PageText>({
  pt: {
    '/': { title: 'Início', description: DESCRIPTION.pt },
    '/recursos': { title: 'Recursos', description: 'Tudo o que o Tamashi faz hoje: ilha, apps, pesquisa, controles, mídia, notificações, bandeja e config.' },
    '/atalhos': { title: 'Atalhos', description: 'Atalhos de teclado do Tamashi: Win, Win+K, Win+Tab, Alt+Tab pela ilha, Ctrl+Alt+Espaço e mais.' },
    '/versoes': { title: 'Versões', description: 'O que mudou em cada versão do Tamashi. Ele se atualiza sozinho e avisa na ilha.' },
    '/apoiar': { title: 'Apoiar', description: 'O Tamashi é grátis e de código aberto. Apoie com uma doação ou com código.' },
    '/privacidade': { title: 'Privacidade', description: 'O que o Tamashi e o site acessam na internet e o que fica só no seu PC.' },
  },
  en: {
    '/': { title: 'Home', description: DESCRIPTION.en },
    '/recursos': { title: 'Features', description: 'Everything Tamashi does today: the island, apps, search, controls, media, notifications, tray and settings.' },
    '/atalhos': { title: 'Shortcuts', description: 'Tamashi keyboard shortcuts: Win, Win+K, Win+Tab, Alt+Tab through the island, Ctrl+Alt+Space and more.' },
    '/versoes': { title: 'Releases', description: 'What changed in each Tamashi version. It updates itself and lets you know on the island.' },
    '/apoiar': { title: 'Support', description: 'Tamashi is free and open source. Support it with a donation or with code.' },
    '/privacidade': { title: 'Privacy', description: 'What Tamashi and this site access on the internet and what stays only on your PC.' },
  },
});

export type Page = { path: PagePath; title: string; description: string; priority: number };

export function pages(lang: Lang): Page[] {
  return PAGE_LIST.map((p) => ({ ...p, ...PAGE_TEXT[lang][p.path] }));
}

// URL absoluta de uma página interna, sem barra sobrando na home.
export function absoluteUrl(path: string): string {
  return `${SITE_URL}${path === '/' ? '' : path}`;
}

// hreflang: as duas versões e o x-default no pt.
export function languageAlternates(path: string): Record<string, string> {
  const out: Record<string, string> = {};
  for (const l of LANGS) out[HTML_LANG[l]] = withLang(path, l);
  out['x-default'] = path;
  return out;
}

export const OG_IMAGE_ALT = localized({
  pt: 'A Tama ao lado da frase "A barra do Windows virou uma ilha viva.", com a ilha do Tamashi no topo da tela',
  en: 'Tama next to the line "The Windows taskbar, now a living island.", with the Tamashi island at the top of the screen',
});

// A capa do filme do hero, na língua da página (o filme tem uma versão por língua).
export const heroPoster = (lang: Lang) => (lang === 'pt' ? '/media/hero.jpg' : `/media/hero-${lang}.jpg`);

export function ogImage(lang: Lang) {
  return { url: heroPoster(lang), width: 1600, height: 900, alt: OG_IMAGE_ALT[lang] };
}

// Metadados que valem para o site inteiro, no idioma da página.
export function siteMetadata(lang: Lang): Metadata {
  const title = `${SITE_NAME} · ${TAGLINE[lang]}`;
  return {
    metadataBase: new URL(SITE_URL),
    title: { default: title, template: `%s · ${SITE_NAME}` },
    description: DESCRIPTION[lang],
    applicationName: SITE_NAME,
    keywords: KEYWORDS[lang],
    category: 'technology',
    alternates: { canonical: withLang('/', lang), languages: languageAlternates('/') },
    icons: { icon: '/icon.png', apple: '/icon.png' },
    openGraph: { type: 'website', locale: OG_LOCALE[lang], siteName: SITE_NAME, title, description: DESCRIPTION[lang], url: withLang('/', lang), images: [ogImage(lang)] },
    twitter: { card: 'summary_large_image', title, description: DESCRIPTION[lang], images: [heroPoster(lang)] },
    robots: { index: true, follow: true, googleBot: { index: true, follow: true, 'max-image-preview': 'large', 'max-video-preview': -1 } },
  };
}

// O openGraph da página substitui o do layout inteiro, então repete imagem e nome do site.
export function pageMeta(path: PagePath, lang: Lang) {
  const p = PAGE_TEXT[lang][path];
  const url = withLang(path, lang);
  return {
    title: p.title,
    description: p.description,
    alternates: { canonical: url, languages: languageAlternates(path) },
    openGraph: { type: 'website' as const, locale: OG_LOCALE[lang], siteName: SITE_NAME, title: `${p.title} · ${SITE_NAME}`, description: p.description, url, images: [ogImage(lang)] },
  };
}
