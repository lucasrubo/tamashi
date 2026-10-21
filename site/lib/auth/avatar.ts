import { localized, type Lang } from '@/lib/i18n';

// Mesmas regras do bucket avatars (migração contas_avatars).
export const AVATAR_TYPES: Record<string, string> = { 'image/png': 'png', 'image/jpeg': 'jpg', 'image/webp': 'webp' };
const MAX = 2 * 1024 * 1024;

const ERRO = localized({
  pt: { empty: 'Escolha uma imagem.', type: 'Use PNG, JPG ou WebP.', size: 'A foto pode ter até 2 MB.' },
  en: { empty: 'Pick an image.', type: 'Use PNG, JPG or WebP.', size: 'The photo can be up to 2 MB.' },
});

export function avatarError(f: { type: string; size: number }, lang: Lang = 'pt'): string | null {
  const t = ERRO[lang];
  if (!f.size) return t.empty;
  if (!Object.hasOwn(AVATAR_TYPES, f.type)) return t.type;
  if (f.size > MAX) return t.size;
  return null;
}

export function avatarPath(uid: string, type: string, now: number): string {
  return `${uid}/${now}.${AVATAR_TYPES[type]}`;
}
