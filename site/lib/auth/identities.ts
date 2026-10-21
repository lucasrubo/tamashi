import { localized, withLang, type Lang } from '@/lib/i18n';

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
export function vinculoPath(code: string, lang: Lang = 'pt'): string {
  return withLang(`/conta?vinculo=${encodeURIComponent(code)}`, lang);
}

type Aviso = { ok: boolean; message: string };

// ?vinculo= em /conta: provedor conectado, removido_<provedor>, ou código de erro do Supabase.
const VINCULO = localized({
  pt: {
    linked: (p: string) => `${p} conectado: agora você entra com ele também.`, unlinked: (p: string) => `${p} desconectado.`,
    taken: 'Essa conta já está ligada a outro usuário do Tamashi.', disabled: 'Conectar outras contas ainda não está ligado. Tenta de novo mais tarde.',
    last: 'Mantenha pelo menos uma forma de entrar.', error: 'Não deu para conectar agora. Tenta de novo?',
  },
  en: {
    linked: (p: string) => `${p} connected: you can sign in with it too now.`, unlinked: (p: string) => `${p} disconnected.`,
    taken: 'That account is already linked to another Tamashi user.', disabled: 'Linking other accounts isn\u2019t turned on yet. Try again later.',
    last: 'Keep at least one way to sign in.', error: 'Couldn\u2019t connect right now. Try again?',
  },
});

export function vinculoMessage(code: string | null | undefined, lang: Lang = 'pt'): Aviso | null {
  if (!code || code === 'access_denied') return null;
  const t = VINCULO[lang];
  if (isProvider(code)) return { ok: true, message: t.linked(PROVIDER_LABEL[code]) };
  const removido = code.startsWith('removido_') ? code.slice('removido_'.length) : '';
  if (isProvider(removido)) return { ok: true, message: t.unlinked(PROVIDER_LABEL[removido]) };
  if (code === 'identity_already_exists') return { ok: false, message: t.taken };
  if (code === 'manual_linking_disabled') return { ok: false, message: t.disabled };
  if (code === 'ultimo') return { ok: false, message: t.last };
  return { ok: false, message: t.error };
}
