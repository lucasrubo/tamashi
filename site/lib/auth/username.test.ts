import { describe, it, expect } from 'vitest';
import { normalizeUsername, usernameError } from './username';

describe('username', () => {
  it('normaliza', () => expect(normalizeUsername('  Lucas.R ')).toBe('lucas.r'));
  it.each(['abc', 'lucas_rubo', 'a.b.c', 'x'.repeat(20)])('aceita %j', (u) => expect(usernameError(u)).toBeNull());
  it.each([
    ['ab', 'Use de 3 a 20 caracteres.'],
    ['x'.repeat(21), 'Use de 3 a 20 caracteres.'],
    ['lucas rubo', 'Só letras minúsculas, números, _ e ponto.'],
    ['Lucas', 'Só letras minúsculas, números, _ e ponto.'],
    ['.lucas', 'Não pode começar nem terminar com ponto.'],
    ['lucas.', 'Não pode começar nem terminar com ponto.'],
  ])('recusa %j', (u, msg) => expect(usernameError(u)).toBe(msg));
});
