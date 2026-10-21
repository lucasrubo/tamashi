'use server';
import { revalidatePath } from 'next/cache';
import type { SupabaseClient } from '@supabase/supabase-js';
import { requireAdmin, adminRpc } from '@/lib/admin/guard';
import { supabaseEnv } from '@/lib/supabase';
import { MEDIA_BUCKET, splitNotes } from '@/lib/releases';
import {
  caminhoValido, FALHA_MIDIA, itemValido, LEGENDA_MAX, MENSAGENS_MIDIA, midiaCaminho, midiaErro, SOLTO_MIN_MS,
} from '@/lib/admin/midia';

type Resultado = { ok: boolean; message: string };
export type Envio = { ok: true; caminho: string; url: string; chave: string } | { ok: false; message: string };

const idValido = (id: unknown): id is number => Number.isSafeInteger(id) && (id as number) > 0;
const legendaValida = (s: unknown): s is string => typeof s === 'string' && s.trim().length <= LEGENDA_MAX;
const FICOU_NO_STORAGE = { ok: false, message: 'Saiu da versão, mas o arquivo ficou no Storage. Use "Limpar arquivos soltos".' };
const SOBROU = ' O arquivo ficou no Storage: use "Limpar arquivos soltos".';

function revalidar() {
  revalidatePath('/admin/versoes');
  revalidatePath('/versoes');
}

// Quantos itens as notas da release têm (o item citado vai de 1 até isso).
async function totalNotas(supabase: SupabaseClient, filtro: { release: number } | { midia: number }): Promise<number | null> {
  let notes: unknown;
  if ('release' in filtro) {
    const { data, error } = await supabase.from('releases').select('notes').eq('id', filtro.release).maybeSingle();
    if (error) return null;
    notes = data?.notes;
  } else {
    // release_media → releases é muitos-para-um: o PostgREST devolve um objeto.
    const { data, error } = await supabase.from('release_media').select('releases(notes)').eq('id', filtro.midia).maybeSingle();
    if (error) return null;
    notes = (data as unknown as { releases: { notes: string } | null } | null)?.releases?.notes;
  }
  return typeof notes === 'string' ? splitNotes(notes).length : null;
}

// Apaga do bucket e diz se deu certo.
async function apagarArquivos(supabase: SupabaseClient, caminhos: string[]): Promise<boolean> {
  if (!caminhos.length) return true;
  const { error } = await supabase.storage.from(MEDIA_BUCKET).remove(caminhos);
  return !error;
}

// Envio recusado: o arquivo sai do bucket; se nem isso der, a mensagem avisa.
async function recusar(supabase: SupabaseClient, caminho: string, r: Resultado): Promise<Resultado> {
  return (await apagarArquivos(supabase, [caminho])) ? r : { ok: false, message: r.message + SOBROU };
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

// Passo 2: com o arquivo no Storage, liga ele à release. Recusa certa do banco
// tira o arquivo do bucket; erro sem resposta (timeout) só apaga se a linha
// de fato não existe.
export async function adicionarMidia(releaseId: number, caminho: string, legenda: string, item: number | null): Promise<Resultado> {
  const supabase = await requireAdmin();
  if (!idValido(releaseId)) return MENSAGENS_MIDIA.inexistente;
  if (!caminhoValido(releaseId, caminho)) return MENSAGENS_MIDIA.caminho_invalido;
  if (!legendaValida(legenda)) return MENSAGENS_MIDIA.legenda_longa;
  if (item !== null) {
    const total = await totalNotas(supabase, { release: releaseId });
    if (total === null) return FALHA_MIDIA;
    if (!itemValido(item, total)) return MENSAGENS_MIDIA.item_invalido;
  }

  let res: string;
  try {
    res = await adminRpc<string>(supabase, 'admin_release_midia_adicionar', {
      p_release: releaseId, p_caminho: caminho, p_legenda: legenda.trim(), p_item: item,
    });
  } catch {
    const { data, error } = await supabase.from('release_media').select('id').eq('path', caminho).maybeSingle();
    if (error) return FALHA_MIDIA;
    if (data) {
      revalidar();
      return MENSAGENS_MIDIA.ok;
    }
    return recusar(supabase, caminho, FALHA_MIDIA);
  }
  if (res !== 'ok') return recusar(supabase, caminho, MENSAGENS_MIDIA[res] ?? FALHA_MIDIA);
  revalidar();
  return MENSAGENS_MIDIA.ok;
}

// O navegador desistiu depois de enviar (o PUT ou o passo 2 falharam): tira o
// arquivo, se nenhuma linha usa ele.
export async function descartarEnvio(releaseId: number, caminho: string): Promise<Resultado> {
  const supabase = await requireAdmin();
  if (!idValido(releaseId) || !caminhoValido(releaseId, caminho)) return MENSAGENS_MIDIA.caminho_invalido;
  const { data, error } = await supabase.from('release_media').select('id').eq('path', caminho).maybeSingle();
  if (error) return FALHA_MIDIA;
  if (data) return MENSAGENS_MIDIA.ok;
  return (await apagarArquivos(supabase, [caminho])) ? { ok: true, message: 'Descartado.' } : FALHA_MIDIA;
}

// Arquivos da pasta da release que nenhuma linha usa (envio interrompido,
// remoção que falhou no Storage). Os muito novos ficam: podem estar no meio
// de um envio.
export async function limparSoltos(releaseId: number): Promise<Resultado> {
  const supabase = await requireAdmin();
  if (!idValido(releaseId)) return MENSAGENS_MIDIA.inexistente;
  const pasta = String(releaseId);
  const [arquivos, linhas] = await Promise.all([
    supabase.storage.from(MEDIA_BUCKET).list(pasta, { limit: 1000 }),
    supabase.from('release_media').select('path').eq('release_id', releaseId),
  ]);
  if (arquivos.error || linhas.error) return FALHA_MIDIA;
  const usados = new Set((linhas.data ?? []).map((l) => l.path));
  const limite = Date.now() - SOLTO_MIN_MS;
  const soltos = (arquivos.data ?? [])
    .filter((o) => o.id && !usados.has(`${pasta}/${o.name}`) && new Date(o.created_at ?? 0).getTime() < limite)
    .map((o) => `${pasta}/${o.name}`);
  if (!soltos.length) return { ok: true, message: 'Nenhum arquivo solto.' };
  if (!(await apagarArquivos(supabase, soltos))) return FALHA_MIDIA;
  return { ok: true, message: soltos.length === 1 ? '1 arquivo solto apagado.' : `${soltos.length} arquivos soltos apagados.` };
}

export async function editarMidia(id: number, legenda: string, item: number | null): Promise<Resultado> {
  const supabase = await requireAdmin();
  if (!idValido(id)) return MENSAGENS_MIDIA.inexistente;
  if (!legendaValida(legenda)) return MENSAGENS_MIDIA.legenda_longa;
  if (item !== null) {
    const total = await totalNotas(supabase, { midia: id });
    if (total === null) return MENSAGENS_MIDIA.inexistente;
    if (!itemValido(item, total)) return MENSAGENS_MIDIA.item_invalido;
  }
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
  revalidar();
  if (!(await apagarArquivos(supabase, [caminho]))) return FICOU_NO_STORAGE;
  return { ok: true, message: 'Removido.' };
}
