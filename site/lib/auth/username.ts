// Mesma regra do check em public.profiles (migração contas_perfis).
export function normalizeUsername(raw: string): string {
  return raw.trim().toLowerCase();
}

export function usernameError(u: string): string | null {
  if (u.length < 3 || u.length > 20) return 'Use de 3 a 20 caracteres.';
  if (!/^[a-z0-9_.]+$/.test(u)) return 'Só letras minúsculas, números, _ e ponto.';
  if (u.startsWith('.') || u.endsWith('.')) return 'Não pode começar nem terminar com ponto.';
  return null;
}
