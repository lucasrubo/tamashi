// Login no app desktop: o Tamashi abre /app/conectar?desafio=... e, depois de
// entrar no site, o navegador devolve tamashi://entrar?codigo=... para ele.
export const APP_PATH = '/app/conectar';

// Desafio PKCE: base64url (sem =) do sha256 do segredo que só o app tem.
export function isDesafio(s: unknown): s is string {
  return typeof s === 'string' && /^[A-Za-z0-9_-]{43}$/.test(s);
}

export function isCodigoApp(s: unknown): s is string {
  return typeof s === 'string' && /^[0-9a-f]{48}$/.test(s);
}

export function appLoginUrl(codigo: string): string {
  return `tamashi://entrar?codigo=${encodeURIComponent(codigo)}`;
}

export function conectarPath(desafio: string): string {
  return `${APP_PATH}?desafio=${encodeURIComponent(desafio)}`;
}
