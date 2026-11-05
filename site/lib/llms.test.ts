import { describe, it, expect } from 'vitest';
import { buildLlmsTxt } from './llms';
import { RECURSOS } from '@/content/recursos';
import { ATALHOS } from '@/content/atalhos';
import { FAQ } from '@/content/faq';

describe('buildLlmsTxt', () => {
  const pt = buildLlmsTxt('pt');
  const en = buildLlmsTxt('en');

  it('segue o formato do llmstxt.org: H1, resumo em citação e seções H2', () => {
    expect(pt.startsWith('# Tamashi\n\n> ')).toBe(true);
    expect(pt).toContain('\n## Páginas\n');
    expect(pt).toContain('\n## Optional\n');
    expect(en.startsWith('# Tamashi\n\n> ')).toBe(true);
    expect(en).toContain('\n## Pages\n');
    expect(en).toContain('\n## Optional\n');
  });

  it('traz todos os recursos, atalhos e perguntas na língua de cada um', () => {
    for (const lang of ['pt', 'en'] as const) {
      const txt = lang === 'pt' ? pt : en;
      for (const r of RECURSOS[lang]) expect(txt).toContain(`### ${r.title}`);
      for (const a of ATALHOS[lang]) expect(txt).toContain(`**${a.keys.join(' + ')}**`);
      for (const f of FAQ[lang]) expect(txt).toContain(`### ${f.q}`);
    }
  });

  it('os links levam às páginas da língua e cada arquivo aponta o outro', () => {
    expect(en).toContain('/en/recursos');
    expect(en).not.toContain('## Páginas');
    expect(en).toContain('/llms.txt');
    expect(pt).toContain('/en/llms.txt');
  });
});
