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

export type FieldState = { ok: boolean; message: string };

async function session() {
  const supabase = await createClient();
  const { data } = await supabase.auth.getUser();
  if (!data.user) redirect('/entrar?voltar=/conta');
  return { supabase, user: data.user };
}

export async function updateUsername(_prev: FieldState, form: FormData): Promise<FieldState> {
  const { supabase, user } = await session();
  const username = normalizeUsername(String(form.get('username') ?? ''));
  const erro = usernameError(username);
  if (erro) return { ok: false, message: erro };
  const { error } = await supabase.from('profiles').update({ username }).eq('id', user.id);
  if (error?.code === '23505') return { ok: false, message: 'Esse username já está em uso.' };
  if (error) return { ok: false, message: 'Não deu para salvar agora.' };
  revalidatePath('/conta');
  return { ok: true, message: 'Salvo.' };
}

export async function uploadAvatar(_prev: FieldState, form: FormData): Promise<FieldState> {
  const { supabase, user } = await session();
  const file = form.get('foto');
  if (!(file instanceof File)) return { ok: false, message: 'Escolha uma imagem.' };
  const erro = avatarError(file);
  if (erro) return { ok: false, message: erro };

  const path = avatarPath(user.id, file.type, Date.now());
  const bucket = supabase.storage.from('avatars');
  const { error } = await bucket.upload(path, file, { contentType: file.type, upsert: false });
  if (error) return { ok: false, message: 'Não deu para enviar a foto.' };

  const { data: pub } = bucket.getPublicUrl(path);
  const { error: erroPerfil } = await supabase.from('profiles').update({ avatar_url: pub.publicUrl }).eq('id', user.id);
  if (erroPerfil) {
    await bucket.remove([path]);
    return { ok: false, message: 'Não deu para trocar a foto.' };
  }

  // Só depois de salvar apaga as fotos anteriores da pasta.
  const { data: antigas } = await bucket.list(user.id);
  const sobras = (antigas ?? []).map((o) => `${user.id}/${o.name}`).filter((p) => p !== path);
  if (sobras.length) await bucket.remove(sobras);

  revalidatePath('/conta');
  return { ok: true, message: 'Foto trocada.' };
}

export async function createInvite(): Promise<FieldState> {
  const { supabase } = await session();
  const { error } = await supabase.rpc('criar_convite');
  if (error) {
    console.error('criar_convite', error);
    return { ok: false, message: error.message === 'sem convites' ? 'Você não tem convites sobrando.' : 'Não deu para criar o convite agora.' };
  }
  revalidatePath('/conta');
  return { ok: true, message: '' };
}

export async function deleteAccount(_prev: FieldState, form: FormData): Promise<FieldState> {
  const { supabase, user } = await session();
  const { data: perfil } = await supabase.from('profiles').select('username').eq('id', user.id).single();
  if (normalizeUsername(String(form.get('confirmar') ?? '')) !== perfil?.username) {
    return { ok: false, message: 'Digite seu username para confirmar.' };
  }
  const falha = { ok: false, message: 'Não deu para excluir agora. Tenta de novo?' };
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
  redirect('/');
}

// Liga Google ou Discord à conta logada: vai ao provedor e volta pelo callback.
export async function linkProvider(form: FormData): Promise<void> {
  const provider = String(form.get('provider'));
  if (!isProvider(provider)) redirect('/conta');
  const { supabase } = await session();
  const origin = (await headers()).get('origin') ?? SITE_URL;
  const redirectTo = `${origin}/auth/callback?voltar=${encodeURIComponent(vinculoPath(provider))}`;
  const { data, error } = await supabase.auth.linkIdentity({ provider, options: { redirectTo } });
  if (error || !data.url) {
    console.error('linkIdentity', error);
    redirect(vinculoPath(error?.code ?? 'erro'));
  }
  redirect(data.url);
}

export async function unlinkProvider(form: FormData): Promise<void> {
  const provider = String(form.get('provider'));
  if (!isProvider(provider)) redirect('/conta');
  const { supabase } = await session();
  const { data } = await supabase.auth.getUserIdentities();
  const identities = data?.identities ?? [];
  const alvo = identities.find((i) => i.provider === provider);
  if (!alvo) redirect('/conta');
  if (!canUnlink(identities.length)) redirect(vinculoPath('ultimo'));
  const { error } = await supabase.auth.unlinkIdentity(alvo);
  if (error) {
    console.error('unlinkIdentity', error);
    redirect(vinculoPath(error.code ?? 'erro'));
  }
  revalidatePath('/conta');
  redirect(vinculoPath(`removido_${provider}`));
}
