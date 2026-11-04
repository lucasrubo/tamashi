import { describe, it, expect } from 'vitest';
import { compraDaSessao, doacaoDaSessao, dolares, isSessionId, precoTexto, temLicenca } from './compra';

const USER = '00000000-0000-0000-0000-0000000000c1';
const sessao = (extra: Record<string, unknown> = {}) => ({
  id: 'cs_test_1', payment_status: 'paid', client_reference_id: USER, amount_total: 599, currency: 'usd', ...extra,
});

describe('compraDaSessao', () => {
  it('sessão paga vira compra', () => {
    expect(compraDaSessao(sessao())).toEqual({ session: 'cs_test_1', user: USER, valor: 599, moeda: 'usd' });
  });
  it('sem pagamento devido também', () => {
    expect(compraDaSessao(sessao({ payment_status: 'no_payment_required', amount_total: 0 }))).not.toBeNull();
  });
  it('sessão ainda não paga não vira compra', () => {
    expect(compraDaSessao(sessao({ payment_status: 'unpaid' }))).toBeNull();
  });
  it('sem usuário válido não vira compra', () => {
    expect(compraDaSessao(sessao({ client_reference_id: null }))).toBeNull();
    expect(compraDaSessao(sessao({ client_reference_id: 'x' }))).toBeNull();
  });
});

describe('isSessionId', () => {
  it('aceita o id do Checkout e recusa o resto', () => {
    expect(isSessionId('cs_test_a1B2c3D4e5F6g7H8')).toBe(true);
    expect(isSessionId('cs_live_a1B2c3D4e5F6g7H8')).toBe(true);
    expect(isSessionId('{CHECKOUT_SESSION_ID}')).toBe(false);
    expect(isSessionId('cs_test_../x')).toBe(false);
    expect(isSessionId(undefined)).toBe(false);
  });
});

describe('precoTexto', () => {
  it('formata em dólar nas duas línguas', () => {
    expect(precoTexto('en')).toBe('$5.99');
    expect(precoTexto('pt')).toBe('US$ 5,99');
  });
});

describe('temLicenca', () => {
  it('a compra vale mais que o brinde, e sem nenhum não há licença', () => {
    expect(temLicenca({ comprado_em: '2026-11-04', brinde_em: '2026-11-04' })).toBe('paga');
    expect(temLicenca({ comprado_em: null, brinde_em: '2026-11-04' })).toBe('brinde');
    expect(temLicenca({ comprado_em: null, brinde_em: null })).toBeNull();
    expect(temLicenca({})).toBeNull();
  });
});

describe('doacaoDaSessao', () => {
  const doacao = (extra: Record<string, unknown> = {}) => sessao({ metadata: { tipo: 'doacao' }, amount_total: 1000, ...extra });
  it('doação paga vira doação, nunca compra', () => {
    expect(doacaoDaSessao(doacao())).toEqual({ session: 'cs_test_1', user: USER, valor: 1000, moeda: 'usd' });
    expect(compraDaSessao(doacao())).toBeNull();
  });
  it('a compra da licença não vira doação', () => {
    expect(doacaoDaSessao(sessao())).toBeNull();
    expect(doacaoDaSessao(sessao({ metadata: { tipo: 'licenca' } }))).toBeNull();
  });
  it('doação não paga ou de zero não conta', () => {
    expect(doacaoDaSessao(doacao({ payment_status: 'unpaid' }))).toBeNull();
    expect(doacaoDaSessao(doacao({ amount_total: 0, payment_status: 'no_payment_required' }))).toBeNull();
  });
});

describe('dolares', () => {
  it('formata centavos', () => {
    expect(dolares(1050, 'en')).toBe('$10.50');
    expect(dolares(1050, 'pt')).toBe('US$ 10,50');
  });
});
