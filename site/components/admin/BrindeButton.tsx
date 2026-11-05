'use client';

import { useEffect, useState, useTransition } from 'react';
import { brindeUsuario } from '@/app/admin/actions';

// Dá ou revoga o brinde. Primeiro clique pede confirmação por 4 s; o segundo salva.
export function BrindeButton({ userId, temBrinde }: { userId: string; temBrinde: boolean }) {
  const [confirmando, setConfirmando] = useState(false);
  const [aviso, setAviso] = useState<{ ok: boolean; message: string } | null>(null);
  const [pending, startTransition] = useTransition();

  useEffect(() => {
    if (!confirmando) return;
    const t = setTimeout(() => setConfirmando(false), 4000);
    return () => clearTimeout(t);
  }, [confirmando]);

  if (aviso?.ok) return <span className="text-small text-muted">{aviso.message}</span>;

  function clicar() {
    if (!confirmando) {
      setAviso(null);
      setConfirmando(true);
      return;
    }
    setConfirmando(false);
    startTransition(async () => {
      try {
        setAviso(await brindeUsuario(userId, !temBrinde));
      } catch {
        setAviso({ ok: false, message: 'Não deu para salvar agora.' });
      }
    });
  }

  const rotulo = temBrinde ? 'Revogar brinde' : 'Dar brinde';
  const perigo = temBrinde && confirmando;
  return (
    <span className="inline-flex items-center gap-2 whitespace-nowrap">
      <button type="button" onClick={clicar} disabled={pending}
        className={`rounded-full border px-3 py-1 text-small font-medium disabled:opacity-60 ${perigo ? 'border-danger bg-danger text-bg' : confirmando ? 'border-accent bg-accent text-bg' : 'border-line hover:border-accent'}`}>
        {pending ? 'Salvando…' : confirmando ? 'Confirmar' : rotulo}
      </button>
      {aviso && <span role="alert" className="text-small text-danger">{aviso.message}</span>}
    </span>
  );
}
