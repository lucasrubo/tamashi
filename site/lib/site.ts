// Dados do site usados em metadados, sitemap, robots e llms.txt.
// SITE_URL sobrescreve; na Vercel vale o domínio de produção do projeto.
function siteUrl(): string {
  const raw = process.env.SITE_URL ?? (process.env.VERCEL_PROJECT_PRODUCTION_URL ? `https://${process.env.VERCEL_PROJECT_PRODUCTION_URL}` : 'http://localhost:3000');
  return raw.replace(/\/+$/, '');
}

export const SITE_URL = siteUrl();
export const SITE_NAME = 'Tamashi';
export const SITE_TAGLINE = 'A barra do Windows virou uma ilha viva';
export const SITE_DESCRIPTION =
  'Tamashi troca a barra de tarefas do Windows 11 por uma ilha que abre quando você precisa: apps, pesquisa, controles, mídia e notificações, com animação de verdade. Beta fechado.';

// Páginas públicas, na ordem do menu. Usadas no sitemap e no llms.txt.
export const PAGES = [
  { path: '/', title: 'Início', description: SITE_DESCRIPTION, priority: 1 },
  { path: '/recursos', title: 'Recursos', description: 'Tudo o que o Tamashi faz hoje: ilha, apps, pesquisa, controles, mídia, notificações, bandeja e config.', priority: 0.9 },
  { path: '/atalhos', title: 'Atalhos', description: 'Atalhos de teclado do Tamashi: Win, Win+K, Win+Tab, Alt+Tab pela ilha, Ctrl+Alt+Espaço e mais.', priority: 0.8 },
  { path: '/versoes', title: 'Versões', description: 'O que mudou em cada versão do Tamashi. Ele se atualiza sozinho e avisa na ilha.', priority: 0.6 },
  { path: '/feedback', title: 'Feedback', description: 'Mural de ideias e bugs do Tamashi: mande a sua e curta as dos outros.', priority: 0.5 },
  { path: '/privacidade', title: 'Privacidade', description: 'Quais dados o Tamashi e o site guardam, para quê e como desligar.', priority: 0.3 },
] as const;

export type PagePath = (typeof PAGES)[number]['path'];

export const OG_IMAGE = { url: '/media/hero.jpg', width: 1600, height: 900, alt: 'A Tama ao lado da frase "A barra do Windows virou uma ilha viva.", com a ilha do Tamashi no topo da tela' };

// O openGraph da página substitui o do layout inteiro, então repete imagem e nome do site.
export function pageMeta(path: PagePath) {
  const p = PAGES.find((x) => x.path === path)!;
  return {
    title: p.title,
    description: p.description,
    alternates: { canonical: p.path },
    openGraph: { type: 'website' as const, locale: 'pt_BR', siteName: SITE_NAME, title: `${p.title} · ${SITE_NAME}`, description: p.description, url: p.path, images: [OG_IMAGE] },
  };
}
