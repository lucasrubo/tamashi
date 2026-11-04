'use client';
import { useState } from 'react';
import { useLang } from '@/lib/i18n-client';

export type ItemLetreiro = { titulo: string; detalhe: string; destaque?: boolean };

const T = {
  pt: { pausar: 'Pausar o letreiro', tocar: 'Retomar o letreiro' },
  en: { pausar: 'Pause the ticker', tocar: 'Resume the ticker' },
};

// Faixa que corre sozinha com as versões de verdade; a lista vai duas vezes para o laço não ter emenda.
export function Letreiro({ itens, rotulo }: { itens: ItemLetreiro[]; rotulo: string }) {
  const t = T[useLang()];
  const [parado, setParado] = useState(false);
  if (!itens.length) return null;

  const faixa = (copia: boolean) => itens.map((it, i) => (
    <li key={`${copia}-${i}`} aria-hidden={copia || undefined} className="flex w-72 shrink-0 flex-col justify-center border-r border-line px-6 py-5">
      {it.destaque
        ? <p className="font-mono text-heading text-accent tabular-nums">{it.titulo}</p>
        : <p className="truncate font-medium">{it.titulo}</p>}
      <p className={`truncate text-small text-muted ${it.destaque ? 'font-mono' : ''}`}>{it.detalhe}</p>
    </li>
  ));

  return (
    <div className="relative left-1/2 w-sangria -translate-x-1/2 border-y border-line">
      <div className="overflow-hidden [mask-image:linear-gradient(to_right,transparent,#000_8%,#000_92%,transparent)]">
        <ul aria-label={rotulo} className="flex w-max animate-letreiro hover:[animation-play-state:paused] motion-reduce:animate-none" style={{ animationPlayState: parado ? 'paused' : undefined }}>
          {faixa(false)}
          {faixa(true)}
        </ul>
      </div>
      <button
        type="button" onClick={() => setParado((p) => !p)} aria-label={parado ? t.tocar : t.pausar}
        className="absolute top-1/2 right-4 grid size-9 -translate-y-1/2 place-items-center rounded-full border border-line bg-surface text-fg transition-colors hover:border-accent"
      >
        {parado
          ? <svg viewBox="0 0 16 16" aria-hidden className="ml-0.5 size-3.5 fill-current"><path d="M4.5 2.9v10.2a.8.8 0 0 0 1.2.7l8-5.1a.8.8 0 0 0 0-1.4l-8-5.1a.8.8 0 0 0-1.2.7Z" /></svg>
          : <svg viewBox="0 0 16 16" aria-hidden className="size-3.5 fill-current"><rect x="3.5" y="2.5" width="3" height="11" rx="1" /><rect x="9.5" y="2.5" width="3" height="11" rx="1" /></svg>}
      </button>
    </div>
  );
}
