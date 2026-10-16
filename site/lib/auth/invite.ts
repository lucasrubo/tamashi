// Cookie curto que leva o convite através do login (Google/Discord/e-mail).
export const INVITE_COOKIE = 'tamashi_convite';

// Mesmo alfabeto de public.gerar_codigo(): sem 0, O, 1, l e I.
const CODE = /^[A-HJ-NP-Za-km-z2-9]{10}$/;

export function isInviteCode(s: string): boolean {
  return CODE.test(s);
}

export function inviteUrl(origin: string, codigo: string): string {
  return `${origin.replace(/\/+$/, '')}/convite/${codigo}`;
}
