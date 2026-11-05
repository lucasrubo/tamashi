'use server';
import { revalidatePath } from 'next/cache';
import { requireAdmin, adminRpc } from '@/lib/admin/guard';
import { isStatusFeedback } from '@/lib/admin/feedback';
import { isStatusBacklog, isTipoBacklog } from '@/lib/admin/backlog';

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

const MENSAGENS_BRINDE: Record<string, { ok: boolean; message: string }> = {
  inexistente: { ok: false, message: 'Usuário não encontrado.' },
};
const FALHA_BRINDE = { ok: false, message: 'Não deu para salvar agora.' };

// Dá ou revoga o Tamashi de brinde (a licença sem pagamento). Revogar não mexe em quem pagou.
export async function brindeUsuario(userId: string, dar: boolean): Promise<{ ok: boolean; message: string }> {
  const supabase = await requireAdmin();
  if (typeof userId !== 'string' || !UUID.test(userId)) return MENSAGENS_BRINDE.inexistente;
  if (typeof dar !== 'boolean') return FALHA_BRINDE;
  let res: string;
  try {
    res = await adminRpc<string>(supabase, 'admin_brinde', { p_user: userId, p_dar: dar });
  } catch {
    return FALHA_BRINDE;
  }
  revalidatePath('/admin/usuarios');
  if (res === 'ok') return { ok: true, message: dar ? 'Brinde dado.' : 'Brinde revogado.' };
  if (res === 'ja_estava') return { ok: true, message: dar ? 'Já tinha brinde.' : 'Já estava sem brinde.' };
  return MENSAGENS_BRINDE[res] ?? FALHA_BRINDE;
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
  revalidatePath('/admin/backlog/feedback');
  revalidatePath('/feedback');
  return MENSAGENS_FEEDBACK[res] ?? FALHA_FEEDBACK;
}

const MENSAGENS_BACKLOG: Record<string, { ok: boolean; message: string }> = {
  ok: { ok: true, message: 'Salvo.' },
  inexistente: { ok: false, message: 'Item não encontrado.' },
  status_invalido: { ok: false, message: 'Status inválido.' },
  versao_invalida: { ok: false, message: 'Essa versão não foi publicada.' },
  titulo_invalido: { ok: false, message: 'Dê um título de até 200 caracteres.' },
  notas_longas: { ok: false, message: 'As notas passam de 4000 caracteres.' },
  tipo_invalido: { ok: false, message: 'Tipo inválido.' },
  feedback_inexistente: { ok: false, message: 'Feedback não encontrado.' },
  ja_no_backlog: { ok: false, message: 'Esse feedback já está no backlog.' },
};

function revalidarBacklog() {
  revalidatePath('/admin/backlog');
  revalidatePath('/admin/backlog/feedback');
  revalidatePath('/feedback');
}

// Cria um item do backlog, à mão ou a partir de um feedback (feedbackId).
export async function criarBacklog(titulo: string, notas: string, tipo: string, feedbackId: number | null): Promise<{ ok: boolean; message: string }> {
  const supabase = await requireAdmin();
  if (typeof titulo !== 'string' || titulo.trim().length === 0 || titulo.trim().length > 200) return MENSAGENS_BACKLOG.titulo_invalido;
  if (typeof notas !== 'string' || notas.length > 4000) return MENSAGENS_BACKLOG.notas_longas;
  if (!isTipoBacklog(tipo)) return MENSAGENS_BACKLOG.tipo_invalido;
  if (feedbackId !== null && (!Number.isSafeInteger(feedbackId) || feedbackId <= 0)) return MENSAGENS_BACKLOG.feedback_inexistente;
  let res: string;
  try {
    res = await adminRpc<string>(supabase, 'admin_backlog_criar', { p_titulo: titulo, p_notas: notas, p_tipo: tipo, p_feedback: feedbackId });
  } catch {
    return FALHA_FEEDBACK;
  }
  revalidarBacklog();
  return MENSAGENS_BACKLOG[res] ?? FALHA_FEEDBACK;
}

// Troca o status de um item; a versão só vale para feito (e resolve o feedback de origem).
export async function atualizarBacklog(id: number, status: string, versao: string): Promise<{ ok: boolean; message: string }> {
  const supabase = await requireAdmin();
  if (!Number.isSafeInteger(id) || id <= 0) return MENSAGENS_BACKLOG.inexistente;
  if (!isStatusBacklog(status)) return MENSAGENS_BACKLOG.status_invalido;
  const v = status === 'feito' && typeof versao === 'string' ? versao.trim() : '';
  if (v.length > 32) return MENSAGENS_BACKLOG.versao_invalida;
  let res: string;
  try {
    res = await adminRpc<string>(supabase, 'admin_backlog_status', { p_id: id, p_status: status, p_versao: v });
  } catch {
    return FALHA_FEEDBACK;
  }
  revalidarBacklog();
  return MENSAGENS_BACKLOG[res] ?? FALHA_FEEDBACK;
}
