import { describe, it, expect } from 'vitest';
import { resgateMessage, loginErrorMessage } from './messages';

describe('mensagens', () => {
  it('resgate', () => {
    expect(resgateMessage('ok')).toBe('Convite aceito: você já está liberado no beta.');
    expect(resgateMessage('usado')).toBe('Esse convite já foi usado. Você entrou na fila.');
    expect(resgateMessage('invalido')).toBe('Esse convite não existe. Você entrou na fila.');
    expect(resgateMessage('proprio')).toBe('Esse convite é seu: mande para um amigo.');
    expect(resgateMessage('ja_liberado')).toBe('Você já está liberado; o convite continua livre.');
  });
  it('erros de login', () => {
    expect(loginErrorMessage('otp_expired')).toBe('O link expirou. Peça outro.');
    expect(loginErrorMessage('access_denied')).toBeNull();
    expect(loginErrorMessage(null)).toBeNull();
    expect(loginErrorMessage('qualquer_outro')).toBe('Não deu para entrar. Tenta de novo?');
  });
});
