export type Resgate = 'ok' | 'invalido' | 'usado' | 'proprio' | 'ja_liberado';

const RESGATE: Record<Resgate, string> = {
  ok: 'Convite aceito: você já está liberado no beta.',
  usado: 'Esse convite já foi usado. Você entrou na fila.',
  invalido: 'Esse convite não existe. Você entrou na fila.',
  proprio: 'Esse convite é seu: mande para um amigo.',
  ja_liberado: 'Você já está liberado; o convite continua livre.',
};

export function resgateMessage(r: Resgate): string {
  return RESGATE[r];
}

// Códigos que o Supabase devolve em ?error_code= ou que o callback repassa.
// access_denied = a pessoa cancelou no Google/Discord: sem aviso.
export function loginErrorMessage(code: string | null | undefined): string | null {
  if (!code || code === 'access_denied') return null;
  if (code === 'otp_expired') return 'O link expirou. Peça outro.';
  return 'Não deu para entrar. Tenta de novo?';
}
