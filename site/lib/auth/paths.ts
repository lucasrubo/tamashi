// Caminhos internos seguros para voltar depois do login, e quais rotas exigem sessão.
export function safeNext(raw: string | null | undefined, fallback = '/conta'): string {
  if (!raw || !raw.startsWith('/') || raw.startsWith('//') || raw.startsWith('/\\')) return fallback;
  return raw;
}

const PROTECTED = ['/conta'];

export function needsLogin(pathname: string): boolean {
  return PROTECTED.some((p) => pathname === p || pathname.startsWith(`${p}/`));
}
