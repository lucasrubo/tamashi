import { localized, type Lang } from '@/lib/i18n';

export type Resgate = 'ok' | 'invalido' | 'proprio' | 'ja_vinculado';

// O convite só liga a conta a quem convidou; não libera nada.
const RESGATE = localized<Record<Resgate, string>>({
  pt: {
    ok: 'Convite aceito: sua conta ficou ligada a quem te convidou.',
    invalido: 'Esse convite não existe.',
    proprio: 'Esse convite é seu: mande para um amigo.',
    ja_vinculado: 'Sua conta já está ligada a outro convite.',
  },
  en: {
    ok: 'Invite accepted: your account is now linked to whoever invited you.',
    invalido: 'That invite doesn\u2019t exist.',
    proprio: 'That invite is yours: send it to a friend.',
    ja_vinculado: 'Your account is already linked to another invite.',
  },
});

export function resgateMessage(r: Resgate, lang: Lang = 'pt'): string {
  return RESGATE[lang][r];
}

// Códigos que o Supabase devolve em ?error_code= ou que o callback repassa.
// access_denied = a pessoa cancelou no Google/Discord: sem aviso.
export function loginErrorMessage(code: string | null | undefined, lang: Lang = 'pt'): string | null {
  if (!code || code === 'access_denied') return null;
  if (code === 'otp_expired') return lang === 'en' ? 'The link expired. Ask for another one.' : 'O link expirou. Peça outro.';
  return lang === 'en' ? 'Couldn\u2019t sign you in. Try again?' : 'Não deu para entrar. Tenta de novo?';
}
