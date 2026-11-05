import { ATALHOS, GESTOS } from '@/content/atalhos';
import { FAQ } from '@/content/faq';
import { RECURSOS } from '@/content/recursos';
import { withLang } from '@/lib/i18n';
import { DESCRIPTION, SITE_NAME, absoluteUrl, pages } from '@/lib/site';

// llms.txt (https://llmstxt.org): resumo em Markdown para modelos de linguagem,
// montado do mesmo conteúdo das páginas para não ficar desatualizado.
// Fica em pt-BR, com uma seção apontando as páginas em inglês.
export function buildLlmsTxt(): string {
  const url = absoluteUrl;
  const lines: string[] = [
    `# ${SITE_NAME}`,
    '',
    `> ${DESCRIPTION.pt}`,
    '',
    'Tamashi é um app para Windows 11 que esconde a barra de tarefas e põe no topo da tela uma ilha que se abre com o mouse ou com a tecla Windows. É vendido por licença vitalícia (US$ 5,99, pagamento único) na conta do site, onde fica o download. O site é em português do Brasil, com versão em inglês em /en.',
    '',
    '## Páginas',
    '',
    ...pages('pt').map((p) => `- [${p.title}](${url(p.path)}): ${p.description}`),
    '',
    '## Recursos',
    '',
  ];
  for (const r of RECURSOS.pt) {
    lines.push(`### ${r.title}`, '', r.text, '');
    if (r.bullets.length) lines.push(...r.bullets.map((b) => `- ${b}`), '');
    lines.push(`Mais em ${url('/recursos')}#${r.id}`, '');
  }
  lines.push('## Atalhos de teclado', '');
  for (const a of ATALHOS.pt) lines.push(`- **${a.keys.join(' + ')}** (${a.title}): ${a.text}`);
  lines.push('', '## Gestos com o mouse', '');
  for (const g of GESTOS.pt) lines.push(`- **${g.title}**: ${g.text}`);
  lines.push('', '## Perguntas frequentes', '');
  for (const f of FAQ.pt) lines.push(`### ${f.q}`, '', f.a, '');
  lines.push('## English', '', `> ${DESCRIPTION.en}`, '');
  lines.push(...pages('en').map((p) => `- [${p.title}](${url(withLang(p.path, 'en'))}): ${p.description}`), '');
  lines.push('## Optional', '', `- [Changelog](${url('/versoes')}): notas de cada versão publicada`, `- [Privacidade](${url('/privacidade')}): dados coletados e como desligar o envio de relatórios`, '');
  return lines.join('\n');
}
