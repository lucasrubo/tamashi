import { describe, it, expect, vi } from 'vitest';
import { requestMagicLink } from './magic';

describe('requestMagicLink', () => {
  it('manda para o e-mail normalizado', async () => {
    const send = vi.fn().mockResolvedValue({ ok: true });
    const r = await requestMagicLink({ email: ' Foo@X.com ', honeypot: '' }, send);
    expect(send).toHaveBeenCalledWith('foo@x.com');
    expect(r).toEqual({ status: 'sent', message: 'Confira seu e-mail: mandamos o link para foo@x.com.', email: 'foo@x.com' });
  });
  it('honeypot finge sucesso sem mandar', async () => {
    const send = vi.fn();
    const r = await requestMagicLink({ email: 'a@b.com', honeypot: 'spam' }, send);
    expect(send).not.toHaveBeenCalled();
    expect(r.status).toBe('sent');
  });
  it('e-mail inválido', async () => {
    const send = vi.fn();
    const r = await requestMagicLink({ email: 'nope', honeypot: '' }, send);
    expect(send).not.toHaveBeenCalled();
    expect(r).toEqual({ status: 'invalid', message: 'Esse e-mail não parece válido.', email: 'nope' });
  });
  it('limite de envios', async () => {
    const r = await requestMagicLink({ email: 'a@b.com', honeypot: '' }, async () => ({ ok: false, rate: true }));
    expect(r.status).toBe('rate');
    expect(r.message).toBe('Muitos pedidos agora. Tenta de novo em alguns minutos.');
  });
  it('erro do servidor mantém o e-mail', async () => {
    const r = await requestMagicLink({ email: 'a@b.com', honeypot: '' }, async () => { throw new Error('x'); });
    expect(r).toEqual({ status: 'error', message: 'Não deu para mandar agora. Tenta de novo em instantes?', email: 'a@b.com' });
  });
});
