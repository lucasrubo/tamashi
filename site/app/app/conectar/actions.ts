'use server';
import { createClient } from '@/lib/auth/server';
import { appLoginUrl, isCodigoApp, isDesafio } from '@/lib/appLogin';

// Logado no site: cria o código de uso único e devolve o link que abre o app.
export async function criarLinkDoApp(desafio: string): Promise<{ ok: true; url: string } | { ok: false; message: string }> {
  if (!isDesafio(desafio)) return { ok: false, message: 'Abra este link pelo Tamashi.' };
  try {
    const supabase = await createClient();
    const { data: auth } = await supabase.auth.getUser();
    if (!auth.user) return { ok: false, message: 'Entre na sua conta primeiro.' };
    const { data, error } = await supabase.rpc('app_login_criar', { p_desafio: desafio });
    if (error || !isCodigoApp(data)) return { ok: false, message: 'Não deu para conectar agora. Tenta de novo.' };
    return { ok: true, url: appLoginUrl(data) };
  } catch {
    return { ok: false, message: 'Não deu para conectar agora. Tenta de novo.' };
  }
}
