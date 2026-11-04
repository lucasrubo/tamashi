import { describe, it, expect } from 'vitest';
import { compraDoEvento, precoTexto } from './compra';

const USER = '00000000-0000-0000-0000-0000000000c1';
const sessao = (extra: Record<string, unknown> = {}) => ({
  id: 'cs_test_1', payment_status: 'paid', client_reference_id: USER, amount_total: 599, currency: 'usd', ...extra,
});

describe('compraDoEvento', () => {
  it('checkout pago vira compra', () => {
    expect(compraDoEvento({ type: 'checkout.session.completed', data: { object: sessao() } }))
      .toEqual({ session: 'cs_test_1', user: USER, valor: 599, moeda: 'usd' });
  });
  it('pagamento assíncrono confirmado também', () => {
    expect(compraDoEvento({ type: 'checkout.session.async_payment_succeeded', data: { object: sessao() } })).not.toBeNull();
  });
  it('checkout ainda não pago não vira compra', () => {
    expect(compraDoEvento({ type: 'checkout.session.completed', data: { object: sessao({ payment_status: 'unpaid' }) } })).toBeNull();
  });
  it('sem usuário válido não vira compra', () => {
    expect(compraDoEvento({ type: 'checkout.session.completed', data: { object: sessao({ client_reference_id: null }) } })).toBeNull();
    expect(compraDoEvento({ type: 'checkout.session.completed', data: { object: sessao({ client_reference_id: 'x' }) } })).toBeNull();
  });
  it('ignora outros eventos', () => {
    expect(compraDoEvento({ type: 'checkout.session.expired', data: { object: sessao() } })).toBeNull();
  });
});

describe('precoTexto', () => {
  it('formata em dólar nas duas línguas', () => {
    expect(precoTexto('en')).toBe('$5.99');
    expect(precoTexto('pt')).toBe('US$ 5,99');
  });
});
