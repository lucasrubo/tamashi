import { describe, it, expect } from 'vitest';
import { safeNext, needsLogin } from './paths';

describe('safeNext', () => {
  it('aceita caminho interno', () => {
    expect(safeNext('/conta?bemvindo=1')).toBe('/conta?bemvindo=1');
  });
  it.each([null, undefined, '', 'conta', '//evil.com', '/\\evil.com', 'https://evil.com', 'javascript:alert(1)', '/\t/evil.com', '/\n/evil.com', '/\r//evil.com', '/\t\\evil.com'])(
    'recusa %j e usa o padrão', (raw) => expect(safeNext(raw)).toBe('/conta'),
  );
  it('usa o padrão informado', () => {
    expect(safeNext('//x', '/')).toBe('/');
  });
});

describe('needsLogin', () => {
  it.each(['/conta', '/conta/', '/conta/algo', '/app/conectar', '/baixar'])('%s exige login', (p) => expect(needsLogin(p)).toBe(true));
  it.each(['/', '/contato', '/entrar', '/convite/abc'])('%s é público', (p) => expect(needsLogin(p)).toBe(false));
});
