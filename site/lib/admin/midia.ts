// Mesmas regras do bucket release-media (migração release_media).
export const MIDIA_TIPOS: Record<string, string> = {
  'image/png': 'png', 'image/jpeg': 'jpg', 'image/webp': 'webp', 'image/gif': 'gif',
  'video/mp4': 'mp4', 'video/webm': 'webm',
};
export const MIDIA_MAX = 50 * 1024 * 1024;
export const LEGENDA_MAX = 280;
// Arquivo sem linha só conta como solto depois disso: o link assinado vale 2 h.
export const SOLTO_MIN_MS = 3 * 60 * 60 * 1000;

const CAMINHO = /^[0-9]+\/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(png|jpg|webp|gif|mp4|webm)$/;

export function midiaErro(f: { type: string; size: number }): string | null {
  if (!f.size) return 'Escolha um arquivo.';
  if (!Object.hasOwn(MIDIA_TIPOS, f.type)) return 'Use PNG, JPG, WebP, GIF, MP4 ou WebM.';
  if (f.size > MIDIA_MAX) return 'O arquivo pode ter até 50 MB.';
  return null;
}

export function midiaCaminho(releaseId: number, type: string, uuid: string): string {
  return `${releaseId}/${uuid}.${MIDIA_TIPOS[type]}`;
}

export function caminhoValido(releaseId: number, caminho: unknown): caminho is string {
  return typeof caminho === 'string' && CAMINHO.test(caminho) && caminho.startsWith(`${releaseId}/`);
}

// Item das notas que a mídia mostra: 1..total, ou null para nenhum.
export function itemValido(item: unknown, total: number): item is number | null {
  return item === null || (Number.isInteger(item) && (item as number) >= 1 && (item as number) <= Math.min(total, 50));
}

export const MENSAGENS_MIDIA: Record<string, { ok: boolean; message: string }> = {
  ok: { ok: true, message: 'Salvo.' },
  inexistente: { ok: false, message: 'Não encontrado.' },
  caminho_invalido: { ok: false, message: 'Arquivo inválido.' },
  sem_arquivo: { ok: false, message: 'O arquivo não chegou ao Storage.' },
  legenda_longa: { ok: false, message: `A legenda pode ter até ${LEGENDA_MAX} caracteres.` },
  item_invalido: { ok: false, message: 'Esse item não existe nas notas.' },
  direcao_invalida: { ok: false, message: 'Não deu para mover.' },
};
export const FALHA_MIDIA = { ok: false, message: 'Não deu para salvar agora.' };
