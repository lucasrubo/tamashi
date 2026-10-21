'use client';
import { useActionState, useState } from 'react';
import { createInvite, type FieldState } from '@/app/conta/actions';
import { inviteUrl } from '@/lib/auth/invite';
import { useLang } from '@/lib/i18n-client';
import { HTML_LANG, localized, type Lang } from '@/lib/i18n';

export type Convite = { codigo: string; created_at: string; usado_em: string | null; usado_por_username: string | null };

const data = (s: string, lang: Lang) => new Date(s).toLocaleDateString(HTML_LANG[lang], { day: 'numeric', month: 'short' });

const T = localized({
  pt: {
    none: 'Nenhum convite criado ainda.', used: (por: string, quando: string) => `usado${por ? ` por @${por}` : ''} em ${quando}`,
    copied: 'Copiado ✔', copy: 'Copiar link', create: 'Criar convite', left: (n: number) => (n === 1 ? 'Resta 1 convite' : `Restam ${n} convites`),
  },
  en: {
    none: 'No invites created yet.', used: (por: string, quando: string) => `used${por ? ` by @${por}` : ''} on ${quando}`,
    copied: 'Copied ✔', copy: 'Copy link', create: 'Create invite', left: (n: number) => (n === 1 ? '1 invite left' : `${n} invites left`),
  },
});

export function Invites({ convites, saldo, origin }: { convites: Convite[]; saldo: number; origin: string }) {
  const lang = useLang();
  const t = T[lang];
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
        {convites.length === 0 && <li className="py-4 text-small text-muted">{t.none}</li>}
        {convites.map((c) => (
          <li key={c.codigo} className="flex items-center justify-between gap-4 py-3 text-small">
            <span className="font-mono">{c.codigo}</span>
            {c.usado_em
              ? <span className="text-muted">{t.used(c.usado_por_username ?? '', data(c.usado_em, lang))}</span>
              : <button type="button" onClick={() => copiar(c.codigo)} className="text-accent hover:underline">{copiado === c.codigo ? t.copied : t.copy}</button>}
          </li>
        ))}
      </ul>
      <form action={action} className="flex items-center gap-3">
        <button type="submit" disabled={saldo < 1 || pending} className="rounded-full bg-accent px-4 py-2 text-small font-medium text-bg disabled:opacity-50">{t.create}</button>
        <span className="text-small text-muted">{t.left(saldo)}</span>
        {state.message && <span aria-live="polite" className={`text-small ${state.ok ? 'text-muted' : 'text-danger'}`}>{state.message}</span>}
      </form>
    </div>
  );
}
