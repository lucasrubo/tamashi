'use server';
import { revalidatePath } from 'next/cache';
import { headers } from 'next/headers';
import { redirect } from 'next/navigation';
import { createClient } from '@/lib/auth/server';
import { createAdminClient } from '@/lib/auth/admin';
import { normalizeUsername, usernameError } from '@/lib/auth/username';
import { avatarError, avatarPath } from '@/lib/auth/avatar';
import { canUnlink, isProvider, vinculoPath } from '@/lib/auth/identities';
import { SITE_URL } from '@/lib/site';
import { localized, withLang } from '@/lib/i18n';
import { requestLang } from '@/lib/i18n-request';

export type FieldState = { ok: boolean; message: string };

// A conta existe nos dois idiomas: /conta é a rota /pt/conta por dentro.
function revalidateConta() {
  revalidatePath('/[lang]/conta', 'page');
}

const T = localized({
  pt: {
    taken: 'Esse username já está em uso.', saveError: 'Não deu para salvar agora.', saved: 'Salvo.',
    pick: 'Escolha uma imagem.', uploadError: 'Não deu para enviar a foto.', swapError: 'Não deu para trocar a foto.', swapped: 'Foto trocada.',
    noInvites: 'Você não tem convites sobrando.', inviteError: 'Não deu para criar o convite agora.',
    confirm: 'Digite seu username para confirmar.', deleteError: 'Não deu para excluir agora. Tenta de novo?',
  },
  en: {
    taken: 'That username is already taken.', saveError: 'Couldn\u2019t save right now.', saved: 'Saved.',
    pick: 'Pick an image.', uploadError: 'Couldn\u2019t upload the photo.', swapError: 'Couldn\u2019t change the photo.', swapped: 'Photo changed.',
    noInvites: 'You have no invites left.', inviteError: 'Couldn\u2019t create the invite right now.',
    confirm: 'Type your username to confirm.', deleteError: 'Couldn\u2019t delete it right now. Try again?',
  },
});

async function session() {
  const lang = await requestLang();
  const supabase = await createClient();
  const { data } = await supabase.auth.getUser();
  if (!data.user) redirect(withLang(`/entrar?voltar=${encodeURIComponent(withLang('/conta', lang))}`, lang));
  return { supabase, user: data.user, lang, t: T[lang] };
}

export async function updateUsername(_prev: FieldState, form: FormData): Promise<FieldState> {
  const { supabase, user, lang, t } = await session();
  const username = normalizeUsername(String(form.get('username') ?? ''));
  const erro = usernameError(username, lang);
  if (erro) return { ok: false, message: erro };
  const { error } = await supabase.from('profiles').update({ username }).eq('id', user.id);
  if (error?.code === '23505') return { ok: false, message: t.taken };
  if (error) return { ok: false, message: t.saveError };
  revalidateConta();
  return { ok: true, message: t.saved };
}

export async function uploadAvatar(_prev: FieldState, form: FormData): Promise<FieldState> {
  const { supabase, user, lang, t } = await session();
  const file = form.get('foto');
  if (!(file instanceof File)) return { ok: false, message: t.pick };
  const erro = avatarError(file, lang);
  if (erro) return { ok: false, message: erro };

  const path = avatarPath(user.id, file.type, Date.now());
  const bucket = supabase.storage.from('avatars');
  const { error } = await bucket.upload(path, file, { contentType: file.type, upsert: false });
  if (error) return { ok: false, message: t.uploadError };

  const { data: pub } = bucket.getPublicUrl(path);
  const { error: erroPerfil } = await supabase.from('profiles').update({ avatar_url: pub.publicUrl }).eq('id', user.id);
  if (erroPerfil) {
    await bucket.remove([path]);
    return { ok: false, message: t.swapError };
  }

  // Só depois de salvar apaga as fotos anteriores da pasta.
  const { data: antigas } = await bucket.list(user.id);
  const sobras = (antigas ?? []).map((o) => `${user.id}/${o.name}`).filter((p) => p !== path);
  if (sobras.length) await bucket.remove(sobras);

  revalidateConta();
  return { ok: true, message: t.swapped };
}

export async function createInvite(): Promise<FieldState> {
  const { supabase, t } = await session();
  const { error } = await supabase.rpc('criar_convite');
  if (error) {
    console.error('criar_convite', error);
    return { ok: false, message: error.message === 'sem convites' ? t.noInvites : t.inviteError };
  }
  revalidateConta();
  return { ok: true, message: '' };
}

export async function deleteAccount(_prev: FieldState, form: FormData): Promise<FieldState> {
  const { supabase, user, lang, t } = await session();
  const { data: perfil } = await supabase.from('profiles').select('username').eq('id', user.id).single();
  if (normalizeUsername(String(form.get('confirmar') ?? '')) !== perfil?.username) {
    return { ok: false, message: t.confirm };
  }
  const falha = { ok: false, message: t.deleteError };
  try {
    const admin = createAdminClient();
    const { data: fotos } = await admin.storage.from('avatars').list(user.id);
    if (fotos?.length) await admin.storage.from('avatars').remove(fotos.map((o) => `${user.id}/${o.name}`));
    // Em cascata: perfil, linha da waitlist e convites do usuário.
    const { error } = await admin.auth.admin.deleteUser(user.id);
    if (error) {
      console.error('deleteAccount: deleteUser', error);
      return falha;
    }
  } catch (err) {
    console.error('deleteAccount', err);
    return falha;
  }
  await supabase.auth.signOut();
  redirect(withLang('/', lang));
}

// Liga Google ou Discord à conta logada: vai ao provedor e volta pelo callback.
export async function linkProvider(form: FormData): Promise<void> {
  const provider = String(form.get('provider'));
  const { supabase, lang } = await session();
  if (!isProvider(provider)) redirect(withLang('/conta', lang));
  const origin = (await headers()).get('origin') ?? SITE_URL;
  const redirectTo = `${origin}/auth/callback?voltar=${encodeURIComponent(vinculoPath(provider, lang))}`;
  const { data, error } = await supabase.auth.linkIdentity({ provider, options: { redirectTo } });
  if (error || !data.url) {
    console.error('linkIdentity', error);
    redirect(vinculoPath(error?.code ?? 'erro', lang));
  }
  redirect(data.url);
}

export async function unlinkProvider(form: FormData): Promise<void> {
  const provider = String(form.get('provider'));
  const { supabase, lang } = await session();
  if (!isProvider(provider)) redirect(withLang('/conta', lang));
  const { data } = await supabase.auth.getUserIdentities();
  const identities = data?.identities ?? [];
  const alvo = identities.find((i) => i.provider === provider);
  if (!alvo) redirect(withLang('/conta', lang));
  if (!canUnlink(identities.length)) redirect(vinculoPath('ultimo', lang));
  const { error } = await supabase.auth.unlinkIdentity(alvo);
  if (error) {
    console.error('unlinkIdentity', error);
    redirect(vinculoPath(error.code ?? 'erro', lang));
  }
  revalidateConta();
  redirect(vinculoPath(`removido_${provider}`, lang));
}
