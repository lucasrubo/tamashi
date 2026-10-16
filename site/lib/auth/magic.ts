import { normalizeEmail } from '@/lib/waitlist';

export type MagicStatus = 'idle' | 'sent' | 'invalid' | 'rate' | 'error';
export type MagicState = { status: MagicStatus; message: string; email?: string };
type Send = (email: string) => Promise<{ ok: true } | { ok: false; rate: boolean }>;

export async function requestMagicLink(input: { email: string; honeypot: string }, send: Send): Promise<MagicState> {
  if (input.honeypot) return { status: 'sent', message: 'Confira seu e-mail.' }; // bot: finge que deu certo
  const email = normalizeEmail(input.email);
  if (!email) return { status: 'invalid', message: 'Esse e-mail não parece válido.', email: input.email.trim() };
  try {
    const r = await send(email);
    if (r.ok) return { status: 'sent', message: `Confira seu e-mail: mandamos o link para ${email}.`, email };
    if (r.rate) return { status: 'rate', message: 'Muitos pedidos agora. Tenta de novo em alguns minutos.', email };
  } catch (e) {
    console.error('magic link', e);
  }
  return { status: 'error', message: 'Não deu para mandar agora. Tenta de novo em instantes?', email };
}
