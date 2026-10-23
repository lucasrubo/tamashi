'use client';

import { useEffect, useRef, useState, useTransition } from 'react';
import { criarLinkDoApp } from '@/app/app/conectar/actions';
import { useLang } from '@/lib/i18n-client';
import { localized } from '@/lib/i18n';

const T = localized({
  pt: { opening: 'Abrindo…', again: 'Abrir o Tamashi de novo', open: 'Abrir o Tamashi', done: 'Pronto: o Tamashi já está entrando. Pode fechar esta aba.' },
  en: { opening: 'Opening…', again: 'Open Tamashi again', open: 'Open Tamashi', done: 'Done: Tamashi is signing in. You can close this tab.' },
});

// Como no Claude: logo ao chegar já tenta abrir o Tamashi; se o navegador
// não abrir (ou a pessoa fechou o aviso), o botão abre de novo.
export function AbrirApp({ desafio }: { desafio: string }) {
  const t = T[useLang()];
  const [aberto, setAberto] = useState(false);
  const [erro, setErro] = useState<string | null>(null);
  const [pending, startTransition] = useTransition();
  const tentou = useRef(false);

  function abrir() {
    setErro(null);
    startTransition(async () => {
      const r = await criarLinkDoApp(desafio);
      if (!r.ok) {
        setErro(r.message);
        return;
      }
      window.location.href = r.url;
      setAberto(true);
    });
  }

  useEffect(() => {
    if (tentou.current) return;
    tentou.current = true;
    abrir();
    // eslint-disable-next-line react-hooks/exhaustive-deps -- só na chegada
  }, []);

  return (
    <div className="flex flex-col items-center gap-3">
      <button type="button" onClick={abrir} disabled={pending}
        className="rounded-full bg-accent px-6 py-3 font-medium text-bg disabled:opacity-60">
        {pending ? t.opening : aberto ? t.again : t.open}
      </button>
      {aberto && !erro && <p className="text-small text-muted">{t.done}</p>}
      {erro && <p role="alert" className="text-small text-danger">{erro}</p>}
    </div>
  );
}
