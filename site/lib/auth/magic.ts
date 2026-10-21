import { normalizeEmail } from '@/lib/waitlist';
import { localized, type Lang } from '@/lib/i18n';

export type MagicStatus = 'idle' | 'sent' | 'invalid' | 'rate' | 'error';
export type MagicState = { status: MagicStatus; message: string; email?: string };
type Send = (email: string) => Promise<{ ok: true } | { ok: false; rate: boolean }>;

const T = localized({
  pt: {
    check: 'Confira seu e-mail.', invalid: 'Esse e-mail não parece válido.', sent: (e: string) => `Confira seu e-mail: mandamos o link para ${e}.`,
    rate: 'Muitos pedidos agora. Tenta de novo em alguns minutos.', error: 'Não deu para mandar agora. Tenta de novo em instantes?',
  },
  en: {
    check: 'Check your email.', invalid: 'That email doesn\u2019t look valid.', sent: (e: string) => `Check your email: we sent the link to ${e}.`,
    rate: 'Too many requests right now. Try again in a few minutes.', error: 'Couldn\u2019t send it right now. Try again in a moment?',
  },
});

export async function requestMagicLink(input: { email: string; honeypot: string }, send: Send, lang: Lang = 'pt'): Promise<MagicState> {
  const t = T[lang];
  if (input.honeypot) return { status: 'sent', message: t.check }; // bot: finge que deu certo
  const email = normalizeEmail(input.email);
  if (!email) return { status: 'invalid', message: t.invalid, email: input.email.trim() };
  try {
    const r = await send(email);
    if (r.ok) return { status: 'sent', message: t.sent(email), email };
    if (r.rate) return { status: 'rate', message: t.rate, email };
  } catch (e) {
    console.error('magic link', e);
  }
  return { status: 'error', message: t.error, email };
}
