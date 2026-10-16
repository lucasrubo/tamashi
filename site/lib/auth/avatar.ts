// Mesmas regras do bucket avatars (migração contas_avatars).
export const AVATAR_TYPES: Record<string, string> = { 'image/png': 'png', 'image/jpeg': 'jpg', 'image/webp': 'webp' };
const MAX = 2 * 1024 * 1024;

export function avatarError(f: { type: string; size: number }): string | null {
  if (!f.size) return 'Escolha uma imagem.';
  if (!Object.hasOwn(AVATAR_TYPES, f.type)) return 'Use PNG, JPG ou WebP.';
  if (f.size > MAX) return 'A foto pode ter até 2 MB.';
  return null;
}

export function avatarPath(uid: string, type: string, now: number): string {
  return `${uid}/${now}.${AVATAR_TYPES[type]}`;
}
