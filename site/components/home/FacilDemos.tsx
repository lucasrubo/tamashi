import type { ReactNode } from 'react';
import { HOME, type AppIcone, type Bloco } from '@/content/home';
import type { Lang } from '@/lib/i18n';

const ILHA = 'rounded-island bg-island shadow-island ring-1 ring-island-edge ring-inset';

// Traço fino, como os glifos do Segoe Fluent que o app usa.
function Glifo({ children, className = 'size-4' }: { children: ReactNode; className?: string }) {
  return (
    <svg viewBox="0 0 16 16" className={className} fill="none" stroke="currentColor" strokeWidth="1.2" strokeLinecap="round" strokeLinejoin="round">
      {children}
    </svg>
  );
}

// Cores dos apps no mockup: só um quadradinho com a cor de cada um, sem logo.
const APP: Record<AppIcone, { fundo: string; marca: ReactNode }> = {
  code: { fundo: '#2b8ae6', marca: <path d="M11 3 5.5 8 11 13M11 3v10" stroke="#fff" strokeWidth="1.6" /> },
  whatsapp: { fundo: '#25d366', marca: <circle cx="8" cy="8" r="3.6" stroke="#fff" strokeWidth="1.4" /> },
  discord: { fundo: '#5865f2', marca: <path d="M5 6.5h6M5.5 9.5c1.6 1 3.4 1 5 0" stroke="#fff" strokeWidth="1.4" /> },
  claude: { fundo: '#d97757', marca: <path d="M8 3.5v9M3.5 8h9M4.8 4.8l6.4 6.4M11.2 4.8l-6.4 6.4" stroke="#fff" strokeWidth="1.3" /> },
  spotify: { fundo: '#1db954', marca: <path d="M5 6.5c2-.6 4-.4 6 .6M5.5 9c1.6-.4 3.1-.2 4.5.5" stroke="#111" strokeWidth="1.3" /> },
  remoto: { fundo: '#3d7bd9', marca: <path d="M4 5h8v5H4zM6.5 12h3" stroke="#fff" strokeWidth="1.2" /> },
};

function IconeApp({ app }: { app: AppIcone }) {
  const a = APP[app];
  return (
    <svg viewBox="0 0 16 16" className="size-5 shrink-0" fill="none" strokeLinecap="round" strokeLinejoin="round">
      <rect width="16" height="16" rx="4" fill={a.fundo} />
      {a.marca}
    </svg>
  );
}

// A ilha aberta na Pesquisa, como no app: abas em cima, a busca, janelas abertas e apps recentes,
// e a hora com a engrenagem embaixo. Decorativa: o texto ao lado diz o mesmo.
export function PesquisaDemo({ lang }: { lang: Lang }) {
  const { FACIL } = HOME[lang];
  return (
    <div aria-hidden className={`${ILHA} px-4 pt-3 pb-3.5`}>
      <div className="relative flex items-center justify-center gap-2 text-muted">
        {/* A Tama no canto, girando devagar como na ilha. */}
        <span className="absolute left-0 grid size-7 place-items-center rounded-full bg-island-tile">
          <span className="size-3.5 rounded-full border-2 border-[#e8763a] border-t-transparent" />
        </span>
        <span className="grid size-8 place-items-center"><Glifo><rect x="3.5" y="5" width="8" height="7.5" rx="1.2" /><path d="M5.5 3h7v7" /></Glifo></span>
        <span className="grid size-8 place-items-center"><Glifo><rect x="3" y="3" width="4" height="4" rx=".8" /><rect x="9" y="3" width="4" height="4" rx=".8" /><rect x="3" y="9" width="4" height="4" rx=".8" /><rect x="9" y="9" width="4" height="4" rx=".8" /></Glifo></span>
        <span className="grid size-8 place-items-center"><Glifo><path d="M4 3h8v6.5L9.5 13H4z" /><path d="M9.5 13V9.5H12" /></Glifo></span>
        <span className="grid size-8 place-items-center rounded-full bg-island-tile text-fg"><Glifo><circle cx="7" cy="7" r="4" /><path d="m10 10 3 3" /></Glifo></span>
      </div>

      <div className="mt-3 flex items-center rounded-full px-4 py-2.5 ring-1 ring-muted/50">
        <span className="h-4 w-px animate-pulse bg-accent" />
        <span className="ml-1 truncate text-small text-muted">{FACIL.busca}</span>
      </div>

      <ul className="mt-2 grid">
        {FACIL.resultados.map((r, i) => (
          <li key={r.nome} className={`flex items-center gap-3 rounded-tile px-3 py-[0.45rem] ${i === 0 ? 'bg-island-tile' : ''}`}>
            <IconeApp app={r.app} />
            <span className="min-w-0 flex-1 truncate text-small">{r.nome}</span>
            <span className="shrink-0 text-caption text-muted">{r.onde}</span>
          </li>
        ))}
      </ul>

      <div className="mt-2 flex items-center justify-between px-1 text-muted">
        <span className="text-caption tabular-nums text-fg">09:21</span>
        <Glifo><circle cx="8" cy="8" r="2" /><path d="M8 2v1.6M8 12.4V14M2 8h1.6M12.4 8H14M3.8 3.8l1.1 1.1M11.1 11.1l1.1 1.1M3.8 12.2l1.1-1.1M11.1 4.9l1.1-1.1" /></Glifo>
      </div>
    </div>
  );
}

const GLIFO_BLOCO: Record<Bloco['icone'], ReactNode> = {
  ethernet: <><rect x="3" y="3" width="10" height="7" rx="1" /><path d="M8 10v3M5.5 13h5" /></>,
  bluetooth: <path d="m5 5 6 6-3 2.5v-11L11 5 5 11" />,
  som: <><path d="M3 6.5h2L8 4v8L5 9.5H3z" /><path d="M10.5 6a3 3 0 0 1 0 4M12 4.5a5 5 0 0 1 0 7" /></>,
  aviao: <path d="M8 2.5c.6 0 .9.6.9 1.4v3l4.1 2.3v1.3L8.9 9.4v2.4l1.4 1.1v1L8 13.3l-2.3.6v-1l1.4-1.1V9.4L3 10.5V9.2l4.1-2.3v-3c0-.8.3-1.4.9-1.4Z" />,
  energia: <path d="M8 13.5C5 13.5 3.5 11 3.5 8.5 3.5 6 6 3 8 2.5c2 .5 4.5 3.5 4.5 6 0 2.5-1.5 5-4.5 5ZM8 13.5V7" />,
  noturna: <path d="M12.5 10A5 5 0 0 1 6 3.5a5 5 0 1 0 6.5 6.5Z" />,
  acessibilidade: <><circle cx="8" cy="3.5" r="1.2" /><path d="M3.5 6l4.5 1 4.5-1M8 7v3l-2 4M8 10l2 4" /></>,
  legendas: <><rect x="2.5" y="4" width="11" height="8" rx="1.5" /><path d="M5 9.5h3M9.5 9.5h1.5" /></>,
};

function BlocoRapido({ b }: { b: Bloco }) {
  // Ligado: o bloco acende na cor de destaque, como no app; com menu, a seta fica numa metade separada.
  const cor = b.ligado ? 'bg-accent text-bg' : 'bg-island-tile text-fg';
  return (
    <div className="min-w-0">
      <div className={`flex h-12 overflow-hidden rounded-tile ${b.ligado ? '' : 'ring-1 ring-island-edge ring-inset'}`}>
        <span className={`grid flex-1 place-items-center ${cor}`}><Glifo>{GLIFO_BLOCO[b.icone]}</Glifo></span>
        {b.menu && (
          <span className={`grid w-7 place-items-center border-l ${b.ligado ? 'border-bg/20' : 'border-island-edge'} ${cor}`}>
            <Glifo className="size-3"><path d="m4 6 4 4 4-4" /></Glifo>
          </span>
        )}
        {b.mais && <span className={`grid w-5 place-items-center ${cor} text-muted`}><Glifo className="size-2.5"><path d="m6 4 4 4-4 4" /></Glifo></span>}
      </div>
      <p className="mt-1.5 text-center text-[0.7rem] leading-tight text-muted">{b.nome}</p>
    </div>
  );
}

function Barra({ icone, valor }: { icone: ReactNode; valor: number }) {
  return (
    <div className="flex items-center gap-3">
      <div className="relative h-9 flex-1 overflow-hidden rounded-tile bg-island-tile">
        <div className="absolute inset-y-0 left-0 bg-accent/85" style={{ width: `${valor}%` }} />
        <span className="absolute inset-y-0 left-3 grid place-items-center text-bg"><Glifo>{icone}</Glifo></span>
      </div>
      <span className="w-9 text-right text-small tabular-nums">{valor}%</span>
    </div>
  );
}

// A aba Controles do app: os blocos rápidos do Windows e as barras de som e brilho.
export function ControlesDemo({ lang }: { lang: Lang }) {
  const c = HOME[lang].FACIL.controles;
  return (
    <div aria-hidden className={`${ILHA} p-4`}>
      <div className="grid grid-cols-4 gap-x-2.5 gap-y-3">
        {c.blocos.map((b) => <BlocoRapido key={b.icone} b={b} />)}
      </div>
      <div className="mt-4 grid gap-2.5">
        <Barra valor={45} icone={GLIFO_BLOCO.som} />
        <Barra valor={80} icone={<><circle cx="8" cy="8" r="2.5" /><path d="M8 2v1.5M8 12.5V14M2 8h1.5M12.5 8H14M3.8 3.8l1 1M11.2 11.2l1 1M3.8 12.2l1-1M11.2 4.8l1-1" /></>} />
      </div>
      <p className="mt-3 text-right text-caption text-muted">{c.mais}</p>
    </div>
  );
}
