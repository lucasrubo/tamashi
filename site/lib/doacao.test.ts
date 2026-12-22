import { describe, it, expect } from 'vitest';
import { dolares } from './doacao';

describe('dolares', () => {
  it('formata centavos', () => {
    expect(dolares(1050, 'en')).toBe('$10.50');
    expect(dolares(1050, 'pt')).toBe('US$ 10,50');
  });
});
