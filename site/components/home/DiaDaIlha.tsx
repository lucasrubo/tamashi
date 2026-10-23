'use client';
import type { ReactNode } from 'react';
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
    <svg viewBox="0 0 24 12" className="h-3 w-6" fill="none">
      <defs>
        <linearGradient id="onda-som" x1="0" x2="1">
          <stop offset="0" stopColor="#4f7bff" />
          <stop offset="1" stopColor="#b07cff" />
        </linearGradient>
      </defs>
      <path d="M1 6c2-4 4-4 5.5 0s3.5 4 5.5 0 3.5-4 5.5 0 3.5 4 5.5 0" stroke="url(#onda-som)" strokeWidth="1.6" strokeLinecap="round" />
    </svg>
  );
}

// Bolinha da ilha com o número de pendências no canto.
function Contador({ cor, n, children }: { cor: string; n: number; children: ReactNode }) {
  return (
    <span className="relative grid size-7 place-items-center rounded-full bg-island-tile">
      {children}
      <span className="absolute -top-0.5 -right-0.5 grid size-3.5 place-items-center rounded-full text-[0.55rem] font-semibold leading-none text-white tabular-nums" style={{ background: cor }}>{n}</span>
    </span>
  );
}

const PILULA ='flex items-center gap-2.5 bg-island px-4 shadow-island ring-1 ring-island-edge ring-inset';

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
      // Como na ilha: o ícone do app e "App · mensagem" numa linha, e à direita os contadores
      // do Claude (laranja) e do sino (vermelho).
      return (
        <div className={`${PILULA} h-9 max-w-[26rem] min-w-0 rounded-full pr-1.5`}>
          <span className="grid size-4 shrink-0 place-items-center rounded-[4px] bg-[#25d366]">
            <span className="size-2 rounded-full border-[1.5px] border-white" />
          </span>
          <span className="min-w-0 flex-1 truncate text-small">{m.detalhe} · {m.texto}</span>
          <span className="flex shrink-0 items-center gap-1">
            <Contador cor="#e8763a" n={2}>
              <Claude />
            </Contador>
            <Contador cor="#e5484d" n={1}>
              <svg viewBox="0 0 16 16" className="size-3.5 text-fg" fill="none" stroke="currentColor" strokeWidth="1.3" strokeLinejoin="round">
                <path d="M4 11V7.5a4 4 0 0 1 8 0V11l1 1H3zM6.8 13.5a1.3 1.3 0 0 0 2.4 0" />
              </svg>
            </Contador>
          </span>
        </div>
      );
    case 'musica':
      return (
        // Como na ilha: a bolha ao lado dela, com o Claude e a ondinha do som tocando.
        <div className="flex h-9 items-center gap-1.5 rounded-full bg-island py-1 pr-3 pl-1 shadow-island ring-1 ring-island-edge ring-inset">
          <Contador cor="#e8763a" n={2}>
            <Claude />
          </Contador>
          <Onda />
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
