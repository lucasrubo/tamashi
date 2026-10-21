'use client';
import { useActionState } from 'react';
import { updateUsername, type FieldState } from '@/app/conta/actions';
import { useLang } from '@/lib/i18n-client';

export function ProfileForm({ username, email }: { username: string; email: string }) {
  const [state, action, pending] = useActionState(updateUsername, { ok: true, message: '' } as FieldState);
  const en = useLang() === 'en';
  return (
    <form action={action} className="flex flex-col gap-4">
      <label className="flex flex-col gap-1.5">
        <span className="text-small text-muted">Username</span>
        <div className="flex gap-2">
          <input name="username" defaultValue={username} required minLength={3} maxLength={20} autoComplete="username"
            className="min-w-0 flex-1 rounded-full border border-line bg-surface px-4 py-2 text-small outline-none focus:border-accent" />
          <button type="submit" disabled={pending} className="rounded-full bg-accent px-4 py-2 text-small font-medium text-bg disabled:opacity-60">
            {pending ? (en ? 'Saving…' : 'Salvando…') : en ? 'Save' : 'Salvar'}
          </button>
        </div>
        <span aria-live="polite" className={`min-h-5 text-small ${state.ok ? 'text-muted' : 'text-danger'}`}>{state.message}</span>
      </label>
      <div className="flex flex-col gap-1.5">
        <span className="text-small text-muted">{en ? 'Email' : 'E-mail'}</span>
        <span className="text-small">{email}</span>
      </div>
    </form>
  );
}
