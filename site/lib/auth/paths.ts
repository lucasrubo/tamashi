// Caminhos internos seguros para voltar depois do login, e quais rotas exigem sessão.
export function safeNext(raw: string | null | undefined, fallback = '/conta'): string {
  if (!raw || !raw.startsWith('/') || raw.startsWith('//') || raw.startsWith('/\\')) return fallback;
  // O parser de URL ignora tab/CR/LF, então "/\t/evil.com" viraria "//evil.com".
  if (/[\u0000-\u001f\u007f]/.test(raw)) return fallback;
  try {
    if (new URL(raw, 'http://x').origin !== 'http://x') return fallback;
  } catch {
    return fallback;
  }
  return raw;
}

const PROTECTED = ['/conta', '/app/conectar', '/baixar'];

export function needsLogin(pathname: string): boolean {
  return PROTECTED.some((p) => pathname === p || pathname.startsWith(`${p}/`));
}
