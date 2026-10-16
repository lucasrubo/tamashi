'use client';
import { useActionState } from 'react';
import { sendMagicLink } from '@/app/auth/actions';
import type { MagicState } from '@/lib/auth/magic';

const initial: MagicState = { status: 'idle', message: '' };

export function MagicLinkForm({ convite, voltar, label = 'Quero testar' }: { convite?: string; voltar?: string; label?: string }) {
  const [state, action, pending] = useActionState(sendMagicLink, initial);
  const sent = state.status === 'sent';

  return (
    <form action={action} className="flex w-full max-w-md flex-col gap-2">
      <div className="flex gap-2 rounded-full border border-line bg-surface p-1.5 focus-within:border-accent">
        <input
          key={`${state.status}:${state.email ?? ''}`} defaultValue={state.email ?? ''}
          type="email" name="email" required placeholder="seu@email.com" autoComplete="email"
          disabled={sent} aria-label="E-mail"
          className="min-w-0 flex-1 bg-transparent px-3 text-small outline-none placeholder:text-muted"
        />
        {/* honeypot: invisível para gente, irresistível para bot */}
        <input type="text" name="site" tabIndex={-1} autoComplete="off" aria-hidden className="hidden" />
        {convite && <input type="hidden" name="convite" value={convite} />}
        {voltar && <input type="hidden" name="voltar" value={voltar} />}
        <button type="submit" disabled={pending || sent} className="rounded-full bg-accent px-4 py-2 text-small font-medium text-bg disabled:opacity-60">
          {pending ? 'Enviando…' : sent ? 'Link enviado' : label}
        </button>
      </div>
      <p aria-live="polite" className={`min-h-5 px-3 text-small ${state.status === 'invalid' || state.status === 'error' || state.status === 'rate' ? 'text-danger' : 'text-muted'}`}>
        {state.message}
      </p>
    </form>
  );
}
