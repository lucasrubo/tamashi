import { describe, it, expect } from 'vitest';
import { buildLlmsTxt } from './llms';
import { RECURSOS } from '@/content/recursos';
import { ATALHOS } from '@/content/atalhos';
import { FAQ } from '@/content/faq';

describe('buildLlmsTxt', () => {
  const txt = buildLlmsTxt();
  it('segue o formato do llmstxt.org: H1, resumo em citação e seções H2', () => {
    expect(txt.startsWith('# Tamashi\n\n> ')).toBe(true);
    expect(txt).toContain('\n## Páginas\n');
    expect(txt).toContain('\n## Optional\n');
    expect(txt).toContain('\n## English\n');
    expect(txt).toContain('/en/recursos');
  });
  it('traz todos os recursos e atalhos do site', () => {
    for (const r of RECURSOS.pt) expect(txt).toContain(`### ${r.title}`);
    for (const a of ATALHOS.pt) expect(txt).toContain(`**${a.keys.join(' + ')}**`);
    for (const f of FAQ.pt) expect(txt).toContain(`### ${f.q}`);
  });
});
