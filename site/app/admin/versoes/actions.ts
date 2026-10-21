'use server';
import { revalidatePath } from 'next/cache';
import { requireAdmin, adminRpc } from '@/lib/admin/guard';
import { supabaseEnv } from '@/lib/supabase';
import { MEDIA_BUCKET } from '@/lib/releases';
import {
  caminhoValido, FALHA_MIDIA, itemValido, LEGENDA_MAX, MENSAGENS_MIDIA, midiaCaminho, midiaErro,
} from '@/lib/admin/midia';

type Resultado = { ok: boolean; message: string };
export type Envio = { ok: true; caminho: string; url: string; chave: string } | { ok: false; message: string };

const idValido = (id: unknown): id is number => Number.isSafeInteger(id) && (id as number) > 0;
const legendaValida = (s: unknown): s is string => typeof s === 'string' && s.trim().length <= LEGENDA_MAX;

function revalidar() {
  revalidatePath('/admin/versoes');
  revalidatePath('/versoes');
}

// Passo 1 do envio: um link assinado para o navegador mandar o arquivo direto
// ao Storage (o vídeo não passa pelo servidor, que aceita só 3 MB por ação).
export async function prepararEnvio(releaseId: number, tipo: string, tamanho: number): Promise<Envio> {
  const supabase = await requireAdmin();
  if (!idValido(releaseId)) return { ok: false, message: MENSAGENS_MIDIA.inexistente.message };
  const erro = midiaErro({ type: String(tipo), size: Number(tamanho) || 0 });
  if (erro) return { ok: false, message: erro };
  const env = supabaseEnv();
  if (!env) return { ok: false, message: FALHA_MIDIA.message };

  const { data: rel } = await supabase.from('releases').select('id').eq('id', releaseId).maybeSingle();
  if (!rel) return { ok: false, message: MENSAGENS_MIDIA.inexistente.message };

  const caminho = midiaCaminho(releaseId, tipo, crypto.randomUUID());
  const { data, error } = await supabase.storage.from(MEDIA_BUCKET).createSignedUploadUrl(caminho);
  if (error || !data) return { ok: false, message: 'Não deu para preparar o envio.' };
  return { ok: true, caminho, url: data.signedUrl, chave: env.key };
}

// Passo 2: com o arquivo no Storage, liga ele à release. Se o banco recusar,
// o arquivo sai do bucket para não sobrar solto.
export async function adicionarMidia(releaseId: number, caminho: string, legenda: string, item: number | null): Promise<Resultado> {
  const supabase = await requireAdmin();
  if (!idValido(releaseId)) return MENSAGENS_MIDIA.inexistente;
  if (!caminhoValido(releaseId, caminho)) return MENSAGENS_MIDIA.caminho_invalido;
  if (!legendaValida(legenda)) return MENSAGENS_MIDIA.legenda_longa;
  if (!itemValido(item, 50)) return MENSAGENS_MIDIA.item_invalido;
  let res: string;
  try {
    res = await adminRpc<string>(supabase, 'admin_release_midia_adicionar', {
      p_release: releaseId, p_caminho: caminho, p_legenda: legenda.trim(), p_item: item,
    });
  } catch {
    res = '';
  }
  if (res !== 'ok') {
    await supabase.storage.from(MEDIA_BUCKET).remove([caminho]);
    return MENSAGENS_MIDIA[res] ?? FALHA_MIDIA;
  }
  revalidar();
  return MENSAGENS_MIDIA.ok;
}

export async function editarMidia(id: number, legenda: string, item: number | null): Promise<Resultado> {
  const supabase = await requireAdmin();
  if (!idValido(id)) return MENSAGENS_MIDIA.inexistente;
  if (!legendaValida(legenda)) return MENSAGENS_MIDIA.legenda_longa;
  if (!itemValido(item, 50)) return MENSAGENS_MIDIA.item_invalido;
  let res: string;
  try {
    res = await adminRpc<string>(supabase, 'admin_release_midia_editar', { p_id: id, p_legenda: legenda.trim(), p_item: item });
  } catch {
    return FALHA_MIDIA;
  }
  revalidar();
  return MENSAGENS_MIDIA[res] ?? FALHA_MIDIA;
}

export async function moverMidia(id: number, direcao: number): Promise<Resultado> {
  const supabase = await requireAdmin();
  if (!idValido(id)) return MENSAGENS_MIDIA.inexistente;
  if (direcao !== -1 && direcao !== 1) return MENSAGENS_MIDIA.direcao_invalida;
  let res: string;
  try {
    res = await adminRpc<string>(supabase, 'admin_release_midia_mover', { p_id: id, p_direcao: direcao });
  } catch {
    return FALHA_MIDIA;
  }
  revalidar();
  return MENSAGENS_MIDIA[res] ?? FALHA_MIDIA;
}

// Tira do banco primeiro; o arquivo só sai do bucket depois.
export async function removerMidia(id: number): Promise<Resultado> {
  const supabase = await requireAdmin();
  if (!idValido(id)) return MENSAGENS_MIDIA.inexistente;
  let caminho: string;
  try {
    caminho = await adminRpc<string>(supabase, 'admin_release_midia_remover', { p_id: id });
  } catch {
    return FALHA_MIDIA;
  }
  if (!caminho) return MENSAGENS_MIDIA.inexistente;
  await supabase.storage.from(MEDIA_BUCKET).remove([caminho]);
  revalidar();
  return { ok: true, message: 'Removido.' };
}
