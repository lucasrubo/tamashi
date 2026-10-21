'use client';

import { useState, useTransition } from 'react';
import { criarBacklog } from '@/app/admin/actions';
import { NOME_TIPO_BACKLOG, TIPOS_BACKLOG, type TipoBacklog } from '@/lib/admin/backlog';

const CAMPO = 'rounded-md border border-line bg-surface px-3 py-2 outline-none focus:border-accent disabled:opacity-60';

// Novo item do backlog. Com feedbackId, abre por um botão já preenchido com o feedback.
export function BacklogNovo({ feedbackId = null, titulo = '', tipo = 'tarefa' }: {
  feedbackId?: number | null; titulo?: string; tipo?: TipoBacklog;
}) {
  const [aberto, setAberto] = useState(feedbackId === null);
  const [t, setT] = useState(titulo);
  const [notas, setNotas] = useState('');
  const [tp, setTp] = useState<TipoBacklog>(tipo);
  const [aviso, setAviso] = useState<{ ok: boolean; message: string } | null>(null);
  const [pending, startTransition] = useTransition();

  if (!aberto)
    return (
      <button type="button" onClick={() => setAberto(true)}
        className="rounded-full border border-line px-3 py-1 text-small hover:border-accent">
        Para o backlog
      </button>
    );

  function criar(e: React.FormEvent) {
    e.preventDefault();
    setAviso(null);
    startTransition(async () => {
      try {
        const r = await criarBacklog(t, notas, tp, feedbackId);
        setAviso(r);
        if (r.ok && feedbackId === null) {
          setT('');
          setNotas('');
        }
      } catch {
        setAviso({ ok: false, message: 'Não deu para salvar agora.' });
      }
    });
  }

  return (
    <form onSubmit={criar} className="flex w-full flex-col gap-2 md:w-96">
      <input value={t} onChange={(e) => setT(e.target.value)} maxLength={200} required disabled={pending}
        placeholder="O que fazer" aria-label="Título" className={CAMPO} />
      <textarea value={notas} onChange={(e) => setNotas(e.target.value)} maxLength={4000} rows={2} disabled={pending}
        placeholder="Notas (opcional)" aria-label="Notas" className={CAMPO} />
      <div className="flex flex-wrap items-center gap-2">
        <select value={tp} onChange={(e) => setTp(e.target.value as TipoBacklog)} disabled={pending}
          aria-label="Tipo" className={`${CAMPO} py-1 text-small`}>
          {TIPOS_BACKLOG.map((x) => <option key={x} value={x}>{NOME_TIPO_BACKLOG[x]}</option>)}
        </select>
        <button type="submit" disabled={pending || t.trim() === ''}
          className="rounded-full bg-accent px-4 py-1 text-small font-medium text-bg disabled:opacity-60">
          {pending ? 'Salvando…' : 'Adicionar'}
        </button>
        {feedbackId !== null && !pending && (
          <button type="button" onClick={() => { setAberto(false); setAviso(null); }} className="text-small text-muted hover:text-fg">
            Cancelar
          </button>
        )}
        {aviso && <span role={aviso.ok ? undefined : 'alert'} className={`text-small ${aviso.ok ? 'text-muted' : 'text-danger'}`}>{aviso.ok ? 'Adicionado.' : aviso.message}</span>}
      </div>
    </form>
  );
}
