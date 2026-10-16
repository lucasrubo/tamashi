import 'server-only';
import { cookies } from 'next/headers';
import { createServerClient } from '@supabase/ssr';
import type { User } from '@supabase/supabase-js';
import { supabaseEnv } from '@/lib/supabase';

// Cliente com a sessão do usuário (cookies). Em Server Components o set falha
// sem problema: o proxy.ts é quem renova a sessão.
export async function createClient() {
  const env = supabaseEnv();
  if (!env) throw new Error('SUPABASE_URL/SUPABASE_PUBLISHABLE_KEY ausentes');
  const jar = await cookies();
  return createServerClient(env.url, env.key, {
    cookies: {
      getAll: () => jar.getAll(),
      setAll: (list) => {
        try {
          for (const { name, value, options } of list) jar.set(name, value, options);
        } catch {
          // chamado de um Server Component: ignorar
        }
      },
    },
  });
}

export async function getUser(): Promise<User | null> {
  try {
    const supabase = await createClient();
    const { data } = await supabase.auth.getUser();
    return data.user;
  } catch {
    return null;
  }
}
