'use client';
import { useActionState, type ReactNode } from 'react';
import { sendMagicLink } from '@/app/auth/actions';
import type { MagicState } from '@/lib/auth/magic';
import { useLang } from '@/lib/i18n-client';
import { localized } from '@/lib/i18n';

const T = localized({
  pt: { want: 'Quero testar', placeholder: 'seu@email.com', email: 'E-mail', sending: 'Enviando…', sent: 'Link enviado' },
  en: { want: 'I want to try it', placeholder: 'you@email.com', email: 'Email', sending: 'Sending…', sent: 'Link sent' },
});

const initial: MagicState = { status: 'idle', message: '' };

// `aside` vai ao lado do campo (embaixo no celular, onde o campo ficaria apertado), fora do <form>: um form não pode ter outro dentro.
export function MagicLinkForm({ convite, voltar, label, aside }: { convite?: string; voltar?: string; label?: string; aside?: ReactNode }) {
  const t = T[useLang()];
  const [state, action, pending] = useActionState(sendMagicLink, initial);
  const sent = state.status === 'sent';

  return (
    <div className={`flex w-full flex-col gap-2 ${aside ? 'max-w-lg' : 'max-w-md'}`}>
      <div className="flex flex-col gap-2 sm:flex-row sm:items-center">
        <form action={action} className="min-w-0 flex-1">
          <div className="flex gap-2 rounded-full border border-line bg-surface p-1.5 focus-within:border-accent">
            <input
              key={`${state.status}:${state.email ?? ''}`} defaultValue={state.email ?? ''}
              type="email" name="email" required placeholder={t.placeholder} autoComplete="email"
              disabled={sent} aria-label={t.email}
              className="min-w-0 flex-1 bg-transparent px-3 text-small outline-none placeholder:text-muted"
            />
            {/* honeypot: invisível para gente, irresistível para bot */}
            <input type="text" name="site" tabIndex={-1} autoComplete="off" aria-hidden className="hidden" />
            {convite && <input type="hidden" name="convite" value={convite} />}
            {voltar && <input type="hidden" name="voltar" value={voltar} />}
            <button type="submit" disabled={pending || sent} className="shrink-0 whitespace-nowrap rounded-full bg-accent px-4 py-2 text-small font-medium text-bg disabled:opacity-60">
              {pending ? t.sending : sent ? t.sent : label ?? t.want}
            </button>
          </div>
        </form>
        {aside}
      </div>
      <p aria-live="polite" className={`min-h-5 px-3 text-small ${state.status === 'invalid' || state.status === 'error' || state.status === 'rate' ? 'text-danger' : 'text-muted'}`}>
        {state.message}
      </p>
    </div>
  );
}
