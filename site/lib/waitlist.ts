export type WaitlistStatus = 'idle' | 'ok' | 'dup' | 'invalid' | 'error';
export type WaitlistState = { status: WaitlistStatus; message: string; email?: string };
export type InsertResult = { ok: true } | { ok: false; duplicate: boolean };

const EMAIL = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;

export function normalizeEmail(raw: string): string | null {
  const email = raw.trim().toLowerCase();
  return email.length <= 254 && EMAIL.test(email) ? email : null;
}

export async function joinWaitlist(
  input: { email: string; honeypot: string },
  insert: (email: string) => Promise<InsertResult>,
): Promise<WaitlistState> {
  const ok: WaitlistState = { status: 'ok', message: 'Pronto! Te avisamos quando abrir uma vaga.' };
  if (input.honeypot) return ok; // bot: finge que deu certo
  const email = normalizeEmail(input.email);
  if (!email) return { status: 'invalid', message: 'Esse e-mail não parece válido.', email: input.email.trim() };
  try {
    const r = await insert(email);
    if (r.ok) return ok;
    if (r.duplicate) return { status: 'dup', message: 'Você já está na lista ✔' };
  } catch (e) {
    console.error('waitlist insert', e);
  }
  return { status: 'error', message: 'Não deu para salvar agora. Tenta de novo em instantes?', email };
}
