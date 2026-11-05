import { supabaseEnv, restHeaders } from './supabase';

// Quantos aparelhos abriram o Tamashi hoje (public.ativos_hoje). Revalida a cada
// 10 min, como as versões; sem banco ou com erro, null e a home não mostra.
export async function fetchAtivosHoje(fetcher: typeof fetch = fetch): Promise<number | null> {
  const env = supabaseEnv();
  if (!env) return null;
  try {
    const res = await fetcher(`${env.url}/rest/v1/rpc/ativos_hoje`, {
      method: 'POST',
      headers: restHeaders(env.key),
      body: '{}',
      next: { revalidate: 600 },
    } as RequestInit);
    if (!res.ok) return null;
    const n = Number(await res.json());
    return Number.isFinite(n) && n >= 0 ? n : null;
  } catch {
    return null;
  }
}
