// Contas conectadas: Google e Discord ligados à mesma conta do Tamashi
// (vínculo manual do Supabase Auth). O e-mail continua entrando pelo link mágico.
export const PROVIDERS = ['google', 'discord'] as const;
export type Provider = (typeof PROVIDERS)[number];

export const PROVIDER_LABEL: Record<Provider, string> = { google: 'Google', discord: 'Discord' };

export function isProvider(s: string): s is Provider {
  return (PROVIDERS as readonly string[]).includes(s);
}

// O Supabase não deixa tirar a última identidade da conta.
export function canUnlink(identityCount: number): boolean {
  return identityCount > 1;
}

// Para onde o callback volta depois de conectar (ou com o erro do vínculo).
export function vinculoPath(code: string): string {
  return `/conta?vinculo=${encodeURIComponent(code)}`;
}

type Aviso = { ok: boolean; message: string };

// ?vinculo= em /conta: provedor conectado, removido_<provedor>, ou código de erro do Supabase.
export function vinculoMessage(code: string | null | undefined): Aviso | null {
  if (!code || code === 'access_denied') return null;
  if (isProvider(code)) return { ok: true, message: `${PROVIDER_LABEL[code]} conectado: agora você entra com ele também.` };
  const removido = code.startsWith('removido_') ? code.slice('removido_'.length) : '';
  if (isProvider(removido)) return { ok: true, message: `${PROVIDER_LABEL[removido]} desconectado.` };
  if (code === 'identity_already_exists') return { ok: false, message: 'Essa conta já está ligada a outro usuário do Tamashi.' };
  if (code === 'manual_linking_disabled') return { ok: false, message: 'Conectar outras contas ainda não está ligado. Tenta de novo mais tarde.' };
  if (code === 'ultimo') return { ok: false, message: 'Mantenha pelo menos uma forma de entrar.' };
  return { ok: false, message: 'Não deu para conectar agora. Tenta de novo?' };
}
