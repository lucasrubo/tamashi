import { localized, type Lang } from '@/lib/i18n';

// Mesma regra do check em public.profiles (migração contas_perfis).
export function normalizeUsername(raw: string): string {
  return raw.trim().toLowerCase();
}

const ERRO = localized({
  pt: { size: 'Use de 3 a 20 caracteres.', chars: 'Só letras minúsculas, números, _ e ponto.', dot: 'Não pode começar nem terminar com ponto.' },
  en: { size: 'Use 3 to 20 characters.', chars: 'Only lowercase letters, numbers, _ and dots.', dot: 'Can\u2019t start or end with a dot.' },
});

export function usernameError(u: string, lang: Lang = 'pt'): string | null {
  const t = ERRO[lang];
  if (u.length < 3 || u.length > 20) return t.size;
  if (!/^[a-z0-9_.]+$/.test(u)) return t.chars;
  if (u.startsWith('.') || u.endsWith('.')) return t.dot;
  return null;
}
