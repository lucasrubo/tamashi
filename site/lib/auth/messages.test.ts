import { describe, it, expect } from 'vitest';
import { resgateMessage, loginErrorMessage } from './messages';

describe('mensagens', () => {
  it('resgate', () => {
    expect(resgateMessage('ok')).toBe('Convite aceito: sua conta ficou ligada a quem te convidou.');
    expect(resgateMessage('invalido')).toBe('Esse convite não existe.');
    expect(resgateMessage('proprio')).toBe('Esse convite é seu: mande para um amigo.');
    expect(resgateMessage('ja_vinculado')).toBe('Sua conta já está ligada a outro convite.');
    expect(resgateMessage('ok', 'en')).toBe('Invite accepted: your account is now linked to whoever invited you.');
  });
  it('erros de login', () => {
    expect(loginErrorMessage('otp_expired')).toBe('O link expirou. Peça outro.');
    expect(loginErrorMessage('access_denied')).toBeNull();
    expect(loginErrorMessage(null)).toBeNull();
    expect(loginErrorMessage('qualquer_outro')).toBe('Não deu para entrar. Tenta de novo?');
  });
});
