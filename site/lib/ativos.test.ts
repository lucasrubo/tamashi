import { beforeEach, describe, expect, it, vi } from 'vitest';
import { fetchAtivosHoje } from './ativos';

beforeEach(() => {
  process.env.SUPABASE_URL = 'https://x.supabase.co';
  process.env.SUPABASE_PUBLISHABLE_KEY = 'sb_publishable_x';
});

const resposta = (corpo: unknown, ok = true) => vi.fn().mockResolvedValue({ ok, json: async () => corpo }) as unknown as typeof fetch;

describe('fetchAtivosHoje', () => {
  it('chama a rpc e devolve o número', async () => {
    const f = resposta(42);
    expect(await fetchAtivosHoje(f)).toBe(42);
    expect(vi.mocked(f).mock.calls[0][0]).toBe('https://x.supabase.co/rest/v1/rpc/ativos_hoje');
  });
  it('aceita o bigint que vem como texto', async () => {
    expect(await fetchAtivosHoje(resposta('7'))).toBe(7);
  });
  it('erro ou resposta estranha vira null', async () => {
    expect(await fetchAtivosHoje(resposta(null, false))).toBeNull();
    expect(await fetchAtivosHoje(resposta('abc'))).toBeNull();
    expect(await fetchAtivosHoje(vi.fn().mockRejectedValue(new Error('rede')) as unknown as typeof fetch)).toBeNull();
  });
});
