'use client';
import { useActionState, useState } from 'react';
import { deleteAccount, type FieldState } from '@/app/conta/actions';
import { useLang } from '@/lib/i18n-client';
import { localized } from '@/lib/i18n';

const T = localized({
  pt: { open: 'Excluir conta', warn: 'Isso apaga sua conta, sua foto e seus convites livres. A licença comprada se perde. Digite', confirm: 'para confirmar.', deleting: 'Excluindo…', delete: 'Excluir' },
  en: { open: 'Delete account', warn: 'This deletes your account, your photo and your unused invites. A purchased license is lost. Type', confirm: 'to confirm.', deleting: 'Deleting…', delete: 'Delete' },
});

export function DeleteAccount({ username }: { username: string }) {
  const t = T[useLang()];
  const [aberto, setAberto] = useState(false);
  const [state, action, pending] = useActionState(deleteAccount, { ok: true, message: '' } as FieldState);
  if (!aberto) return <button type="button" onClick={() => setAberto(true)} className="text-small text-danger hover:underline">{t.open}</button>;
  return (
    <form action={action} className="flex flex-col gap-2 rounded-tile border border-danger/40 p-4">
      <p className="text-small">{t.warn} <b>{username}</b> {t.confirm}</p>
      <div className="flex gap-2">
        <input name="confirmar" autoComplete="off" className="min-w-0 flex-1 rounded-full border border-line bg-surface px-4 py-2 text-small outline-none focus:border-danger" />
        <button type="submit" disabled={pending} className="rounded-full bg-danger px-4 py-2 text-small font-medium text-bg disabled:opacity-60">{pending ? t.deleting : t.delete}</button>
      </div>
      <span aria-live="polite" className="min-h-5 text-small text-danger">{state.message}</span>
    </form>
  );
}
