import { describe, it, expect } from 'vitest';
import { THEMES, ISLAND, DEFAULT_THEME } from './tokens';

describe('tokens', () => {
  it('espelha config/tokens.json do app', () => {
    expect(THEMES).toEqual({
      vermelho: '#f5837a', azul: '#76c9f9', roxo: '#a07df2', verde: '#88e7c0', branco: '#d6dae3',
    });
    expect(ISLAND).toEqual({ collapsed: { w: 200, h: 34 }, expanded: { w: 760, h: 420 }, radius: 22 });
    expect(DEFAULT_THEME).toBe('branco');
  });
});
