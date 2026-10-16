import { ATALHOS, GESTOS } from '@/content/atalhos';
import { FAQ } from '@/content/faq';
import { RECURSOS } from '@/content/recursos';
import { PAGES, SITE_DESCRIPTION, SITE_NAME, SITE_URL } from '@/lib/site';

// llms.txt (https://llmstxt.org): resumo em Markdown para modelos de linguagem,
// montado do mesmo conteúdo das páginas para não ficar desatualizado.
export function buildLlmsTxt(): string {
  const url = (path: string) => `${SITE_URL}${path === '/' ? '' : path}`;
  const lines: string[] = [
    `# ${SITE_NAME}`,
    '',
    `> ${SITE_DESCRIPTION}`,
    '',
    'Tamashi é um app para Windows 11 que esconde a barra de tarefas e põe no topo da tela uma ilha que se abre com o mouse ou com a tecla Windows. Está em beta fechado: não há download público, só lista de espera no site. O app e o site são em português do Brasil.',
    '',
    '## Páginas',
    '',
    ...PAGES.map((p) => `- [${p.title}](${url(p.path)}): ${p.description}`),
    '',
    '## Recursos',
    '',
  ];
  for (const r of RECURSOS) {
    lines.push(`### ${r.title}`, '', r.text, '');
    if (r.bullets.length) lines.push(...r.bullets.map((b) => `- ${b}`), '');
    lines.push(`Mais em ${url('/recursos')}#${r.id}`, '');
  }
  lines.push('## Atalhos de teclado', '');
  for (const a of ATALHOS) lines.push(`- **${a.keys.join(' + ')}** (${a.title}): ${a.text}`);
  lines.push('', '## Gestos com o mouse', '');
  for (const g of GESTOS) lines.push(`- **${g.title}**: ${g.text}`);
  lines.push('', '## Perguntas frequentes', '');
  for (const f of FAQ) lines.push(`### ${f.q}`, '', f.a, '');
  lines.push('## Optional', '', `- [Changelog](${url('/versoes')}): notas de cada versão publicada`, `- [Privacidade](${url('/privacidade')}): dados coletados e como desligar o envio de relatórios`, '');
  return lines.join('\n');
}
