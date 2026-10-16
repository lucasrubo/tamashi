'use server';
import { revalidatePath } from 'next/cache';
import { requireAdmin, adminRpc } from '@/lib/admin/guard';
import { isStatusFeedback } from '@/lib/admin/feedback';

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

const MENSAGENS_FEEDBACK: Record<string, { ok: boolean; message: string }> = {
  ok: { ok: true, message: 'Salvo.' },
  inexistente: { ok: false, message: 'Feedback não encontrado.' },
  status_invalido: { ok: false, message: 'Status inválido.' },
  versao_invalida: { ok: false, message: 'Essa versão não foi publicada.' },
};
const FALHA_FEEDBACK = { ok: false, message: 'Não deu para salvar agora.' };

// Troca o status de um feedback; a versão só vale para resolvido.
export async function atualizarFeedback(id: number, status: string, versao: string): Promise<{ ok: boolean; message: string }> {
  const supabase = await requireAdmin();
  if (!Number.isSafeInteger(id) || id <= 0) return MENSAGENS_FEEDBACK.inexistente;
  if (!isStatusFeedback(status)) return MENSAGENS_FEEDBACK.status_invalido;
  const v = status === 'resolvido' && typeof versao === 'string' ? versao.trim() : '';
  if (v.length > 32) return MENSAGENS_FEEDBACK.versao_invalida;
  let res: string;
  try {
    res = await adminRpc<string>(supabase, 'admin_feedback_status', { p_id: id, p_status: status, p_versao: v });
  } catch {
    return FALHA_FEEDBACK;
  }
  revalidatePath('/admin/feedback');
  revalidatePath('/feedback');
  return MENSAGENS_FEEDBACK[res] ?? FALHA_FEEDBACK;
}
