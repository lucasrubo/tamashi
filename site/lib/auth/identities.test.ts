import { describe, it, expect } from 'vitest';
import { isProvider, canUnlink, vinculoMessage, vinculoPath } from './identities';

describe('contas conectadas', () => {
  it('só google e discord são provedores', () => {
    expect(isProvider('google')).toBe(true);
    expect(isProvider('discord')).toBe(true);
    expect(isProvider('email')).toBe(false);
    expect(isProvider('github')).toBe(false);
  });

  it('desconectar exige outra forma de entrar', () => {
    expect(canUnlink(1)).toBe(false);
    expect(canUnlink(2)).toBe(true);
  });

  it('caminho de volta do vínculo', () => {
    expect(vinculoPath('google')).toBe('/conta?vinculo=google');
    expect(vinculoPath('identity_already_exists')).toBe('/conta?vinculo=identity_already_exists');
  });

  it('mensagens', () => {
    expect(vinculoMessage('google')).toEqual({ ok: true, message: 'Google conectado: agora você entra com ele também.' });
    expect(vinculoMessage('removido_discord')).toEqual({ ok: true, message: 'Discord desconectado.' });
    expect(vinculoMessage('identity_already_exists')).toEqual({ ok: false, message: 'Essa conta já está ligada a outro usuário do Tamashi.' });
    expect(vinculoMessage('manual_linking_disabled')?.ok).toBe(false);
    expect(vinculoMessage('ultimo')).toEqual({ ok: false, message: 'Mantenha pelo menos uma forma de entrar.' });
    expect(vinculoMessage('access_denied')).toBeNull();
    expect(vinculoMessage(undefined)).toBeNull();
    expect(vinculoMessage('qualquer')).toEqual({ ok: false, message: 'Não deu para conectar agora. Tenta de novo?' });
  });
});
