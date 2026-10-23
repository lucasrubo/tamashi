import { localized, type Lang } from '@/lib/i18n';

export type Resgate = 'ok' | 'invalido' | 'usado' | 'proprio' | 'ja_liberado';

const RESGATE = localized<Record<Resgate, string>>({
  pt: {
    ok: 'Convite aceito: você já está liberado no beta.',
    usado: 'Esse convite já foi usado. Você entrou na fila.',
    invalido: 'Esse convite não existe. Você entrou na fila.',
    proprio: 'Esse convite é seu: mande para um amigo.',
    ja_liberado: 'Você já está liberado; o convite continua livre.',
  },
  en: {
    ok: 'Invite accepted: you\u2019re in the beta.',
    usado: 'That invite has already been used. You\u2019re on the waitlist.',
    invalido: 'That invite doesn\u2019t exist. You\u2019re on the waitlist.',
    proprio: 'That invite is yours: send it to a friend.',
    ja_liberado: 'You\u2019re already in; the invite is still free.',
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
