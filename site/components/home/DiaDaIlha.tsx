'use client';
import { motion } from 'motion/react';
import { useReducedMotionSafe } from '@/lib/useReducedMotionSafe';
import { SPRING } from '@/lib/tokens';
import { HOME, type Momento } from '@/content/home';
import type { Lang } from '@/lib/i18n';

const CLAUDE = '#d97757';
const PRONTO = '#88e7c0';

// O ícone do Claude: oito raios, girando enquanto ele trabalha.
function Claude({ gira }: { gira?: boolean }) {
  return (
    <svg viewBox="0 0 16 16" className={`size-4 shrink-0 ${gira ? 'animate-[spin_3s_linear_infinite]' : ''}`} style={{ color: CLAUDE }}>
      {Array.from({ length: 8 }, (_, i) => (
        <rect key={i} x="7.25" y="1" width="1.5" height="5.5" rx="0.75" fill="currentColor" transform={`rotate(${i * 45} 8 8)`} />
      ))}
    </svg>
  );
}

function Onda() {
  return (
    <svg viewBox="0 0 120 12" className="h-3 w-28 text-accent" fill="none">
      <path d="M0 6 Q5 1 10 6 T20 6 T30 6 Q35 0 40 6 T50 6 T60 6 Q65 2 70 6 T80 6 T90 6 Q95 1 100 6 T110 6 T120 6" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" />
    </svg>
  );
}

const PILULA = 'flex items-center gap-2.5 bg-island px-4 shadow-island ring-1 ring-island-edge ring-inset';

function Pilula({ m, permitir, negar }: { m: Momento; permitir: string; negar: string }) {
  switch (m.tipo) {
    case 'trabalhando':
      return (
        <div className={`${PILULA} h-9 rounded-full`}>
          <Claude gira />
          <span className="text-small">{m.texto}</span>
          <span className="text-caption text-muted tabular-nums">{m.detalhe}</span>
        </div>
      );
    case 'permissao':
      return (
        <div className={`${PILULA} flex-col items-stretch gap-3 rounded-island py-3.5`}>
          <div className="flex items-center gap-2.5"><Claude /><span className="text-small">{m.texto}</span></div>
          <div className="flex gap-2">
            <span className="rounded-full bg-accent px-3 py-1 text-caption font-medium text-bg">{permitir}</span>
            <span className="rounded-full bg-island-tile px-3 py-1 text-caption text-muted">{negar}</span>
          </div>
        </div>
      );
    case 'notificacao':
      return (
        <div className="flex items-center gap-2">
          <div className={`${PILULA} h-9 min-w-0 rounded-full`}>
            <span className="size-2 shrink-0 rounded-full bg-accent" />
            <span className="truncate text-small">{m.texto}</span>
          </div>
          {/* A Tama pulsando na bolha ao lado da ilha. */}
          <div className="grid size-9 shrink-0 place-items-center rounded-full bg-island ring-1 ring-island-edge ring-inset">
            <span className="size-3 animate-pulse rounded-full bg-accent" />
          </div>
        </div>
      );
    case 'musica':
      return (
        <div className={`${PILULA} h-9 flex-col justify-center gap-0.5 rounded-full`}>
          <Onda />
          <span className="text-caption text-muted">12:34</span>
        </div>
      );
    case 'pronto':
      return (
        <div className={`${PILULA} h-9 rounded-full`}>
          <span className="size-2 rounded-full" style={{ background: PRONTO }} />
          <span className="text-small" style={{ color: PRONTO }}>{m.texto}</span>
          <span className="text-caption text-muted tabular-nums">{m.detalhe}</span>
        </div>
      );
  }
}

// Um dia na ilha: cada momento entra no seu tempo quando a seção aparece. É a única animação de
// entrada da home; com movimento reduzido, aparece tudo de uma vez.
export function DiaDaIlha({ lang }: { lang: Lang }) {
  const { VIVA } = HOME[lang];
  const reduced = useReducedMotionSafe();
  return (
    <ol aria-hidden className="relative grid gap-5 before:absolute before:top-2 before:bottom-2 before:left-[3.225rem] before:w-px before:bg-line">
      {VIVA.momentos.map((m, i) => (
        <motion.li
          key={m.hora}
          className="relative grid grid-cols-[2.6rem_minmax(0,1fr)] items-start gap-5"
          initial={reduced ? false : { opacity: 0, y: 12 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true, margin: '-10% 0px' }}
          transition={{ ...SPRING, delay: i * 0.15 }}
        >
          <span className="pt-2 text-caption text-muted tabular-nums">{m.hora}</span>
          <div className="max-w-full min-w-0 justify-self-start">
            <Pilula m={m} permitir={VIVA.permitir} negar={VIVA.negar} />
          </div>
        </motion.li>
      ))}
    </ol>
  );
}
