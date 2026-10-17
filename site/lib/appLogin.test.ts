import { describe, it, expect } from 'vitest';
import { appLoginUrl, conectarPath, isCodigoApp, isDesafio } from './appLogin';

const DESAFIO = 'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM';

describe('isDesafio', () => {
  it('aceita base64url de 43', () => expect(isDesafio(DESAFIO)).toBe(true));
  it.each([undefined, '', 'curto', `${DESAFIO}=`, DESAFIO.replace('-', '+'), `${DESAFIO}a`])('recusa %j', (s) =>
    expect(isDesafio(s)).toBe(false));
});

describe('isCodigoApp', () => {
  it('aceita 48 hex', () => expect(isCodigoApp('a'.repeat(48))).toBe(true));
  it.each(['A'.repeat(48), 'a'.repeat(47), 'g'.repeat(48), null])('recusa %j', (s) => expect(isCodigoApp(s)).toBe(false));
});

describe('links', () => {
  it('monta o link do app', () => expect(appLoginUrl('ab12')).toBe('tamashi://entrar?codigo=ab12'));
  it('monta o caminho de conectar', () => expect(conectarPath(DESAFIO)).toBe(`/app/conectar?desafio=${DESAFIO}`));
});
