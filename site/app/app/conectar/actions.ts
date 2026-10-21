'use server';
import { createClient } from '@/lib/auth/server';
import { appLoginUrl, isCodigoApp, isDesafio } from '@/lib/appLogin';
import { localized } from '@/lib/i18n';
import { requestLang } from '@/lib/i18n-request';

const T = localized({
  pt: { fromApp: 'Abra este link pelo Tamashi.', signIn: 'Entre na sua conta primeiro.', error: 'Não deu para conectar agora. Tenta de novo.' },
  en: { fromApp: 'Open this link from Tamashi.', signIn: 'Sign in to your account first.', error: 'Couldn\u2019t connect right now. Try again.' },
});

// Logado no site: cria o código de uso único e devolve o link que abre o app.
export async function criarLinkDoApp(desafio: string): Promise<{ ok: true; url: string } | { ok: false; message: string }> {
  const t = T[await requestLang()];
  if (!isDesafio(desafio)) return { ok: false, message: t.fromApp };
  try {
    const supabase = await createClient();
    const { data: auth } = await supabase.auth.getUser();
    if (!auth.user) return { ok: false, message: t.signIn };
    const { data, error } = await supabase.rpc('app_login_criar', { p_desafio: desafio });
    if (error || !isCodigoApp(data)) return { ok: false, message: t.error };
    return { ok: true, url: appLoginUrl(data) };
  } catch {
    return { ok: false, message: t.error };
  }
}
