'use server';
import { cookies, headers } from 'next/headers';
import { redirect } from 'next/navigation';
import { createClient } from '@/lib/auth/server';
import { safeNext } from '@/lib/auth/paths';
import { INVITE_COOKIE, isInviteCode } from '@/lib/auth/invite';
import { requestMagicLink, type MagicState } from '@/lib/auth/magic';
import { SITE_URL } from '@/lib/site';
import { withLang } from '@/lib/i18n';
import { requestLang } from '@/lib/i18n-request';

async function origin(): Promise<string> {
  return (await headers()).get('origin') ?? SITE_URL;
}

// O convite atravessa o login (Google/Discord/e-mail) num cookie curto.
async function rememberInvite(form: FormData) {
  const convite = String(form.get('convite') ?? '');
  if (!isInviteCode(convite)) return;
  (await cookies()).set(INVITE_COOKIE, convite, {
    httpOnly: true, sameSite: 'lax', secure: process.env.NODE_ENV === 'production', maxAge: 60 * 60, path: '/',
  });
}

async function callbackUrl(form: FormData): Promise<string> {
  const voltar = safeNext(String(form.get('voltar') ?? ''), withLang('/conta', await requestLang()));
  const convite = String(form.get('convite') ?? '');
  const extra = isInviteCode(convite) ? `&convite=${convite}` : '';
  return `${await origin()}/auth/callback?voltar=${encodeURIComponent(voltar)}${extra}`;
}

export async function sendMagicLink(_prev: MagicState, form: FormData): Promise<MagicState> {
  await rememberInvite(form);
  const emailRedirectTo = await callbackUrl(form);
  const lang = await requestLang();
  return requestMagicLink(
    { email: String(form.get('email') ?? ''), honeypot: String(form.get('site') ?? '') },
    async (email) => {
      const supabase = await createClient();
      const { error } = await supabase.auth.signInWithOtp({ email, options: { emailRedirectTo, shouldCreateUser: true } });
      if (!error) return { ok: true };
      if (error.status === 429 || error.code === 'over_email_send_rate_limit') return { ok: false, rate: true };
      throw error;
    },
    lang,
  );
}

export async function signInWithProvider(form: FormData): Promise<void> {
  const provider = String(form.get('provider'));
  const lang = await requestLang();
  if (provider !== 'google' && provider !== 'discord') redirect(withLang('/entrar', lang));
  await rememberInvite(form);
  const supabase = await createClient();
  const { data, error } = await supabase.auth.signInWithOAuth({ provider, options: { redirectTo: await callbackUrl(form) } });
  if (error || !data.url) redirect(withLang('/entrar?erro=provedor', lang));
  redirect(data.url);
}

export async function signOut(): Promise<void> {
  const supabase = await createClient();
  await supabase.auth.signOut();
  redirect(withLang('/', await requestLang()));
}

export async function redeemInvite(codigo: string): Promise<void> {
  const lang = await requestLang();
  if (!isInviteCode(codigo)) redirect(withLang('/conta?convite=invalido', lang));
  const supabase = await createClient();
  const { data } = await supabase.rpc('resgatar_convite', { p_codigo: codigo });
  redirect(withLang(`/conta?convite=${typeof data === 'string' ? data : 'invalido'}`, lang));
}
