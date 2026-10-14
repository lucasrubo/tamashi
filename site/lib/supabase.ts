// Acesso ao Supabase só no servidor, via PostgREST, com a chave publicável
// (a mesma embutida no app). Sem env → null, e quem chama degrada.
export function supabaseEnv(): { url: string; key: string } | null {
  const url = process.env.SUPABASE_URL;
  const key = process.env.SUPABASE_PUBLISHABLE_KEY;
  return url && key ? { url, key } : null;
}

export function restHeaders(key: string): Record<string, string> {
  return { apikey: key, 'Content-Type': 'application/json' };
}
