'use server';
import { revalidatePath } from 'next/cache';
import { requireAdmin, adminRpc } from '@/lib/admin/guard';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const MENSAGENS: Record<string, { ok: boolean; message: string }> = {
  ok: { ok: true, message: 'Liberado.' },
  ja_liberado: { ok: true, message: 'Já estava liberado.' },
  inexistente: { ok: false, message: 'Usuário não encontrado.' },
};
const FALHA = { ok: false, message: 'Não deu para liberar agora.' };

export async function liberarUsuario(userId: string): Promise<{ ok: boolean; message: string }> {
  // Server action é um endpoint público: confere o admin antes de qualquer coisa.
  const supabase = await requireAdmin();
  if (typeof userId !== 'string' || !UUID.test(userId)) return MENSAGENS.inexistente;
  let res: string;
  try {
    res = await adminRpc<string>(supabase, 'admin_liberar', { p_user: userId });
  } catch {
    return FALHA;
  }
  revalidatePath('/admin/usuarios');
  revalidatePath('/admin');
  return MENSAGENS[res] ?? FALHA;
}
