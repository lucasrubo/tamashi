'use client';

import { useState, useTransition } from 'react';
import { atualizarBacklog } from '@/app/admin/actions';
import { NOME_STATUS_BACKLOG, STATUS_BACKLOG, type StatusBacklog } from '@/lib/admin/backlog';

const CAMPO = 'rounded-full border border-line bg-surface px-3 py-1 text-small outline-none focus:border-accent disabled:opacity-60';

// Status do item e, quando feito, a versão em que entrou. Salva só quando algo mudou.
export function BacklogStatus({ id, status, versao, versoes }: {
  id: number; status: StatusBacklog; versao: string; versoes: string[];
}) {
  const [salvo, setSalvo] = useState({ status, versao });
  const [novo, setNovo] = useState(status);
  // Feito sem versão escolhida sugere a mais recente.
  const [ver, setVer] = useState(versao || versoes[0] || '');
  const [aviso, setAviso] = useState<{ ok: boolean; message: string } | null>(null);
  const [pending, startTransition] = useTransition();

  const versaoFinal = novo === 'feito' ? ver : '';
  const mudou = novo !== salvo.status || versaoFinal !== salvo.versao;
  const opcoes = salvo.versao && !versoes.includes(salvo.versao) ? [salvo.versao, ...versoes] : versoes;

  function salvar() {
    setAviso(null);
    startTransition(async () => {
      try {
        const r = await atualizarBacklog(id, novo, versaoFinal);
        setAviso(r);
        if (r.ok) setSalvo({ status: novo, versao: versaoFinal });
      } catch {
        setAviso({ ok: false, message: 'Não deu para salvar agora.' });
      }
    });
  }

  return (
    <span className="inline-flex flex-wrap items-center justify-end gap-2">
      <select value={novo} onChange={(e) => { setNovo(e.target.value as StatusBacklog); setAviso(null); }}
        disabled={pending} aria-label="Status" className={CAMPO}>
        {STATUS_BACKLOG.map((s) => <option key={s} value={s}>{NOME_STATUS_BACKLOG[s]}</option>)}
      </select>
      {novo === 'feito' && (
        <select value={ver} onChange={(e) => { setVer(e.target.value); setAviso(null); }}
          disabled={pending} aria-label="Versão em que entrou" className={CAMPO}>
          <option value="">Sem versão</option>
          {opcoes.map((v) => <option key={v} value={v}>v{v}</option>)}
        </select>
      )}
      {mudou && (
        <button type="button" onClick={salvar} disabled={pending}
          className="rounded-full bg-accent px-3 py-1 text-small font-medium text-bg disabled:opacity-60">
          {pending ? 'Salvando…' : 'Salvar'}
        </button>
      )}
      {aviso && !mudou && aviso.ok && <span className="text-small text-muted">{aviso.message}</span>}
      {aviso && !aviso.ok && <span role="alert" className="text-small text-danger">{aviso.message}</span>}
    </span>
  );
}
