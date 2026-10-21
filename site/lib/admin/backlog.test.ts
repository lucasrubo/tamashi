import { describe, expect, it } from 'vitest';
import { isStatusBacklog, isTipoBacklog, tituloDoFeedback } from './backlog';

describe('backlog', () => {
  it('reconhece só os status e tipos da tabela', () => {
    expect(isStatusBacklog('fazendo')).toBe(true);
    expect(isStatusBacklog('resolvido')).toBe(false);
    expect(isTipoBacklog('tarefa')).toBe(true);
    expect(isTipoBacklog(1)).toBe(false);
  });

  it('sugere o título pela primeira linha do feedback', () => {
    expect(tituloDoFeedback('  a ilha some\nquando bloqueio a tela')).toBe('a ilha some');
    const longo = tituloDoFeedback('x'.repeat(300));
    expect(longo.length).toBe(120);
    expect(longo.endsWith('…')).toBe(true);
  });
});
