import 'server-only';
import { createClient } from '@supabase/supabase-js';

// Chave secreta: ignora a RLS. Usar só para o que o usuário não pode fazer
// sozinho (excluir a própria conta do Auth e limpar o Storage).
export function createAdminClient() {
  const url = process.env.SUPABASE_URL;
  const key = process.env.SUPABASE_SECRET_KEY;
  if (!url || !key) throw new Error('SUPABASE_URL/SUPABASE_SECRET_KEY ausentes');
  return createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false } });
}
