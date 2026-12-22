import { ATALHOS, GESTOS } from '@/content/atalhos';
import { FAQ } from '@/content/faq';
import { RECURSOS } from '@/content/recursos';
import { localized, withLang, type Lang } from '@/lib/i18n';
import { DESCRIPTION, REPO_URL, SITE_NAME, absoluteUrl, pages } from '@/lib/site';

// llms.txt (https://llmstxt.org): resumo em Markdown para modelos de linguagem,
// montado do mesmo conteúdo das páginas para não ficar desatualizado. Um por língua:
// /llms.txt em pt-BR e /en/llms.txt em inglês, cada um apontando o outro.
const T = localized({
  pt: {
    about: `Tamashi é um app para Windows 11 que esconde a barra de tarefas e põe no topo da tela uma ilha que se abre com o mouse ou com a tecla Windows. É grátis e de código aberto (GPL-3.0); o código e o download ficam no GitHub: ${REPO_URL}. O site é em português do Brasil, com versão em inglês em /en.`,
    pages: 'Páginas', features: 'Recursos', more: 'Mais em', shortcuts: 'Atalhos de teclado', gestures: 'Gestos com o mouse', faq: 'Perguntas frequentes',
    other: 'English', otherLead: 'This file in English:',
    changelog: 'notas de cada versão publicada', privacy: 'o que o app acessa na internet e o que fica no PC',
    changelogName: 'Changelog', privacyName: 'Privacidade',
  },
  en: {
    about: `Tamashi is a Windows 11 app that hides the taskbar and puts an island at the top of the screen that opens with the mouse or the Windows key. It is free and open source (GPL-3.0); the code and the download live on GitHub: ${REPO_URL}. The site is in Brazilian Portuguese, with an English version under /en.`,
    pages: 'Pages', features: 'Features', more: 'More at', shortcuts: 'Keyboard shortcuts', gestures: 'Mouse gestures', faq: 'Frequently asked questions',
    other: 'Português', otherLead: 'Este arquivo em português:',
    changelog: 'notes for every published release', privacy: 'what the app accesses on the internet and what stays on the PC',
    changelogName: 'Changelog', privacyName: 'Privacy',
  },
});

export const llmsPath = (lang: Lang) => withLang('/llms.txt', lang);

export function buildLlmsTxt(lang: Lang = 'pt'): string {
  const t = T[lang];
  const url = (path: string) => absoluteUrl(withLang(path, lang));
  const outra: Lang = lang === 'pt' ? 'en' : 'pt';
  const lines: string[] = [
    `# ${SITE_NAME}`,
    '',
    `> ${DESCRIPTION[lang]}`,
    '',
    t.about,
    '',
    `## ${t.pages}`,
    '',
    ...pages(lang).map((p) => `- [${p.title}](${url(p.path)}): ${p.description}`),
    '',
    `## ${t.features}`,
    '',
  ];
  for (const r of RECURSOS[lang]) {
    lines.push(`### ${r.title}`, '', r.text, '');
    if (r.bullets.length) lines.push(...r.bullets.map((b) => `- ${b}`), '');
    lines.push(`${t.more} ${url('/recursos')}#${r.id}`, '');
  }
  lines.push(`## ${t.shortcuts}`, '');
  for (const a of ATALHOS[lang]) lines.push(`- **${a.keys.join(' + ')}** (${a.title}): ${a.text}`);
  lines.push('', `## ${t.gestures}`, '');
  for (const g of GESTOS[lang]) lines.push(`- **${g.title}**: ${g.text}`);
  lines.push('', `## ${t.faq}`, '');
  for (const f of FAQ[lang]) lines.push(`### ${f.q}`, '', f.a, '');
  lines.push(`## ${t.other}`, '', `${t.otherLead} ${absoluteUrl(llmsPath(outra))}`, '', `> ${DESCRIPTION[outra]}`, '');
  lines.push(...pages(outra).map((p) => `- [${p.title}](${absoluteUrl(withLang(p.path, outra))}): ${p.description}`), '');
  lines.push('## Optional', '', `- [${t.changelogName}](${url('/versoes')}): ${t.changelog}`, `- [${t.privacyName}](${url('/privacidade')}): ${t.privacy}`, '');
  return lines.join('\n');
}
