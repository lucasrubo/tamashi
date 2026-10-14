'use client';
import { useActionState } from 'react';
import { submitWaitlist } from '@/app/actions';
import type { WaitlistState } from '@/lib/waitlist';

const initial: WaitlistState = { status: 'idle', message: '' };

export function WaitlistForm() {
  const [state, action, pending] = useActionState(submitWaitlist, initial);
  const done = state.status === 'ok' || state.status === 'dup';

  return (
    <form action={action} className="flex w-full max-w-md flex-col gap-2">
      <div className="flex gap-2 rounded-full border border-line bg-surface p-1.5 focus-within:border-accent">
        <input
          key={`${state.status}:${state.email ?? ''}`} defaultValue={state.email ?? ''}
          type="email" name="email" required placeholder="seu@email.com" autoComplete="email"
          disabled={done} aria-label="E-mail"
          className="min-w-0 flex-1 bg-transparent px-3 text-small outline-none placeholder:text-muted"
        />
        {/* honeypot: invisível para gente, irresistível para bot */}
        <input type="text" name="site" tabIndex={-1} autoComplete="off" aria-hidden className="hidden" />
        <button
          type="submit" disabled={pending || done}
          className="rounded-full bg-accent px-4 py-2 text-small font-medium text-bg disabled:opacity-60"
        >
          {pending ? 'Enviando…' : done ? 'Na lista' : 'Quero testar'}
        </button>
      </div>
      <p aria-live="polite" className={`min-h-5 px-3 text-small ${state.status === 'invalid' || state.status === 'error' ? 'text-danger' : 'text-muted'}`}>
        {state.message}
      </p>
    </form>
  );
}
