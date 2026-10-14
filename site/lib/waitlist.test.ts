import { describe, it, expect, vi } from 'vitest';
import { normalizeEmail, joinWaitlist } from './waitlist';

describe('normalizeEmail', () => {
  it('apara e põe em minúsculas', () => {
    expect(normalizeEmail('  Foo@Example.COM ')).toBe('foo@example.com');
  });
  it.each(['', 'foo', 'foo@', '@x.com', 'a b@x.com', 'foo@x', `${'a'.repeat(250)}@x.com`])(
    'rejeita %j', (raw) => expect(normalizeEmail(raw)).toBeNull(),
  );
});

describe('joinWaitlist', () => {
  it('insere o e-mail normalizado', async () => {
    const insert = vi.fn().mockResolvedValue({ ok: true });
    const r = await joinWaitlist({ email: ' Foo@X.com', honeypot: '' }, insert);
    expect(insert).toHaveBeenCalledWith('foo@x.com');
    expect(r.status).toBe('ok');
  });
  it('honeypot preenchido finge sucesso sem gravar', async () => {
    const insert = vi.fn();
    const r = await joinWaitlist({ email: 'a@b.com', honeypot: 'http://spam' }, insert);
    expect(insert).not.toHaveBeenCalled();
    expect(r.status).toBe('ok');
  });
  it('e-mail inválido não chama o banco', async () => {
    const insert = vi.fn();
    const r = await joinWaitlist({ email: 'nope', honeypot: '' }, insert);
    expect(insert).not.toHaveBeenCalled();
    expect(r.status).toBe('invalid');
    expect(r.email).toBe('nope');
  });
  it('duplicado responde que já está na lista', async () => {
    const insert = vi.fn().mockResolvedValue({ ok: false, duplicate: true });
    const r = await joinWaitlist({ email: 'a@b.com', honeypot: '' }, insert);
    expect(r).toEqual({ status: 'dup', message: 'Você já está na lista ✔' });
  });
  it('outro erro vira mensagem genérica', async () => {
    const insert = vi.fn().mockRejectedValue(new Error('rede'));
    const r = await joinWaitlist({ email: 'a@b.com', honeypot: '' }, insert);
    expect(r.status).toBe('error');
    expect(r.email).toBe('a@b.com');
  });
});
