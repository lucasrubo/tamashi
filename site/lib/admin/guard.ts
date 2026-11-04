import 'server-only';
import { cache } from 'react';
import { notFound } from 'next/navigation';
import type { SupabaseClient } from '@supabase/supabase-js';
import { createClient } from '@/lib/auth/server';

// Só admin passa; qualquer outro (ou deslogado) recebe 404, como se a rota não existisse.
// cache(): layout, página e actions da mesma requisição conferem uma vez só. O JWT é
// conferido localmente (getClaims, chaves assimétricas) e quem decide é o is_admin no banco.
export const requireAdmin = cache(async (): Promise<SupabaseClient> => {
  let supabase: SupabaseClient;
  try {
    supabase = await createClient();
    const { data } = await supabase.auth.getClaims();
    if (!data?.claims?.sub) notFound();
    const { data: admin, error } = await supabase.rpc('is_admin');
    if (error || admin !== true) notFound();
  } catch (e) {
    // notFound() lança um erro especial do Next: deixa passar.
    if (e && typeof e === 'object' && 'digest' in e) throw e;
    notFound();
  }
  return supabase;
});

export async function adminRpc<T>(supabase: SupabaseClient, fn: string, args?: Record<string, unknown>): Promise<T> {
  const { data, error } = await supabase.rpc(fn, args);
  if (error) throw new Error(`${fn}: ${error.message}`);
  return data as T;
}
