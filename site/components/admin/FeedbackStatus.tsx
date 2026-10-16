'use client';

import { useState, useTransition } from 'react';
import { atualizarFeedback } from '@/app/admin/actions';
import { NOME_STATUS, STATUS_FEEDBACK, type StatusFeedback } from '@/lib/admin/feedback';

const CAMPO = 'rounded-full border border-line bg-surface px-3 py-1 text-small outline-none focus:border-accent disabled:opacity-60';

// Status do feedback e, quando resolvido, a versão em que entrou. Salva só
// quando algo mudou.
export function FeedbackStatus({ id, status, versao, versoes }: {
  id: number; status: StatusFeedback; versao: string; versoes: string[];
}) {
  const [salvo, setSalvo] = useState({ status, versao });
  const [novo, setNovo] = useState(status);
  // Resolvido sem versão escolhida sugere a mais recente.
  const [ver, setVer] = useState(versao || versoes[0] || '');
  const [aviso, setAviso] = useState<{ ok: boolean; message: string } | null>(null);
  const [pending, startTransition] = useTransition();

  const versaoFinal = novo === 'resolvido' ? ver : '';
  const mudou = novo !== salvo.status || versaoFinal !== salvo.versao;
  // A versão já gravada continua na lista, mesmo que a release tenha saído.
  const opcoes = salvo.versao && !versoes.includes(salvo.versao) ? [salvo.versao, ...versoes] : versoes;

  function salvar() {
    setAviso(null);
    startTransition(async () => {
      try {
        const r = await atualizarFeedback(id, novo, versaoFinal);
        setAviso(r);
        if (r.ok) setSalvo({ status: novo, versao: versaoFinal });
      } catch {
        setAviso({ ok: false, message: 'Não deu para salvar agora.' });
      }
    });
  }

  return (
    <span className="inline-flex flex-wrap items-center justify-end gap-2">
      <select value={novo} onChange={(e) => { setNovo(e.target.value as StatusFeedback); setAviso(null); }}
        disabled={pending} aria-label="Status" className={CAMPO}>
        {STATUS_FEEDBACK.map((s) => <option key={s} value={s}>{NOME_STATUS[s]}</option>)}
      </select>
      {novo === 'resolvido' && (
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
