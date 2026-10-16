'use client';
import { useActionState, useState } from 'react';
import { createInvite, type FieldState } from '@/app/conta/actions';
import { inviteUrl } from '@/lib/auth/invite';

export type Convite = { codigo: string; created_at: string; usado_em: string | null; usado_por_username: string | null };

const data = (s: string) => new Date(s).toLocaleDateString('pt-BR', { day: 'numeric', month: 'short' });

export function Invites({ convites, saldo, origin }: { convites: Convite[]; saldo: number; origin: string }) {
  const [copiado, setCopiado] = useState<string | null>(null);
  const [state, action, pending] = useActionState(createInvite, { ok: true, message: '' } as FieldState);
  const copiar = async (c: string) => {
    await navigator.clipboard.writeText(inviteUrl(origin, c));
    setCopiado(c);
    setTimeout(() => setCopiado(null), 1500);
  };
  return (
    <div className="flex flex-col gap-4">
      <ul className="divide-y divide-line border-y border-line">
        {convites.length === 0 && <li className="py-4 text-small text-muted">Nenhum convite criado ainda.</li>}
        {convites.map((c) => (
          <li key={c.codigo} className="flex items-center justify-between gap-4 py-3 text-small">
            <span className="font-mono">{c.codigo}</span>
            {c.usado_em
              ? <span className="text-muted">usado{c.usado_por_username ? ` por @${c.usado_por_username}` : ''} em {data(c.usado_em)}</span>
              : <button type="button" onClick={() => copiar(c.codigo)} className="text-accent hover:underline">{copiado === c.codigo ? 'Copiado ✔' : 'Copiar link'}</button>}
          </li>
        ))}
      </ul>
      <form action={action} className="flex items-center gap-3">
        <button type="submit" disabled={saldo < 1 || pending} className="rounded-full bg-accent px-4 py-2 text-small font-medium text-bg disabled:opacity-50">Criar convite</button>
        <span className="text-small text-muted">{saldo === 1 ? 'Resta 1 convite' : `Restam ${saldo} convites`}</span>
        {state.message && <span aria-live="polite" className={`text-small ${state.ok ? 'text-muted' : 'text-danger'}`}>{state.message}</span>}
      </form>
    </div>
  );
}
