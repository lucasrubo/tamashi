'use client';
import { useActionState, useEffect, useRef, useState } from 'react';
import { updateUsername, type FieldState } from '@/app/conta/actions';
import { useLang } from '@/lib/i18n-client';
import { localized } from '@/lib/i18n';

const T = localized({
  pt: { edit: 'Trocar username', save: 'Salvar', saving: 'Salvando…', cancel: 'Cancelar' },
  en: { edit: 'Change username', save: 'Save', saving: 'Saving…', cancel: 'Cancel' },
});

// O @username com um lápis do lado: editar troca o título por um campo, Enter salva e Esc cancela.
export function UsernameForm({ username }: { username: string }) {
  const [state, action, pending] = useActionState(updateUsername, { ok: true, message: '' } as FieldState);
  const [editando, setEditando] = useState(false);
  const [salvo, setSalvo] = useState(state);
  const input = useRef<HTMLInputElement>(null);
  const t = T[useLang()];

  // Salvou: volta ao título (o nome novo vem da página revalidada).
  if (state !== salvo) {
    setSalvo(state);
    if (state.ok) setEditando(false);
  }
  useEffect(() => {
    if (editando) input.current?.select();
  }, [editando]);

  if (!editando) {
    return (
      <div className="flex min-w-0 flex-col">
        <div className="flex min-w-0 items-center gap-1.5">
          <h1 className="truncate text-title font-semibold">@{username}</h1>
          <button type="button" onClick={() => setEditando(true)} aria-label={t.edit} title={t.edit}
            className="grid size-7 shrink-0 place-items-center rounded-full text-muted transition-colors hover:bg-fg/8 hover:text-fg">
            <svg viewBox="0 0 24 24" aria-hidden className="size-4 fill-none stroke-current" strokeWidth={1.8} strokeLinecap="round" strokeLinejoin="round"><path d="M4.5 19.5h4l10-10a2.8 2.8 0 0 0-4-4l-10 10z" /><path d="m13.5 6.5 4 4" /></svg>
          </button>
        </div>
        {state.ok && state.message && <span aria-live="polite" className="text-caption text-muted">{state.message}</span>}
      </div>
    );
  }

  return (
    <form action={action} className="flex min-w-0 flex-col gap-1.5" onKeyDown={(e) => { if (e.key === 'Escape') setEditando(false); }}>
      <label className="flex min-w-0 items-center rounded-full border border-line bg-surface pl-3 focus-within:border-accent">
        <span aria-hidden className="text-small text-muted">@</span>
        <span className="sr-only">Username</span>
        <input ref={input} name="username" defaultValue={username} required minLength={3} maxLength={20} autoComplete="username"
          className="min-w-0 flex-1 bg-transparent py-1.5 pr-3 pl-0.5 text-small outline-none" />
      </label>
      <div className="flex items-center gap-2">
        <button type="submit" disabled={pending} className="rounded-full bg-accent px-3 py-1 text-caption font-medium text-bg disabled:opacity-60">
          {pending ? t.saving : t.save}
        </button>
        <button type="button" onClick={() => setEditando(false)} className="rounded-full px-2 py-1 text-caption text-muted hover:text-fg">{t.cancel}</button>
      </div>
      {!state.ok && <span aria-live="polite" className="text-caption text-danger">{state.message}</span>}
    </form>
  );
}
