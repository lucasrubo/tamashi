import { HOME } from '@/content/home';
import type { Lang } from '@/lib/i18n';

const ILHA = 'rounded-island bg-island shadow-island ring-1 ring-island-edge ring-inset';

// A ilha aberta na Pesquisa, com uma busca já digitada. Decorativa: o texto ao lado diz o mesmo.
export function PesquisaDemo({ lang }: { lang: Lang }) {
  const { FACIL } = HOME[lang];
  return (
    <div aria-hidden className={`${ILHA} p-4`}>
      <div className="flex items-center gap-3 rounded-tile bg-island-tile px-3.5 py-2.5">
        <svg viewBox="0 0 16 16" className="size-4 text-muted" fill="none" stroke="currentColor" strokeWidth="1.5"><circle cx="7" cy="7" r="4.5" /><path d="m10.5 10.5 3 3" strokeLinecap="round" /></svg>
        <span className="text-body">{FACIL.busca}</span>
        <span className="-ml-2 h-5 w-px animate-pulse bg-accent" />
      </div>
      <ul className="mt-3 grid gap-1">
        {FACIL.resultados.map((r, i) => (
          <li key={r.nome} className={`flex items-center gap-3 rounded-tile px-3 py-2 ${i === 0 ? 'bg-island-tile' : ''}`}>
            <span className={`size-7 shrink-0 rounded-key ${i === 0 ? 'bg-accent/80' : 'bg-island-tile ring-1 ring-island-edge'}`} />
            <span className="min-w-0 flex-1 truncate text-small">{r.nome}</span>
            <span className="text-caption text-muted">{r.onde}</span>
          </li>
        ))}
      </ul>
    </div>
  );
}

function Barra({ rotulo, valor }: { rotulo: string; valor: number }) {
  return (
    <div>
      <span className="text-caption text-muted">{rotulo}</span>
      <div className="mt-1.5 h-2 rounded-full bg-island-tile">
        <div className="h-full rounded-full bg-accent" style={{ width: `${valor}%` }} />
      </div>
    </div>
  );
}

export function ControlesDemo({ lang }: { lang: Lang }) {
  const c = HOME[lang].FACIL.controles;
  return (
    <div aria-hidden className={`${ILHA} grid gap-4 p-5`}>
      <Barra rotulo={c.volume} valor={64} />
      <Barra rotulo={c.brilho} valor={82} />
      <div className="grid grid-cols-2 gap-2">
        {[c.bluetooth, c.wifi].map((n) => (
          <span key={n} className="flex items-center gap-2 truncate rounded-tile bg-island-tile px-3 py-2.5 text-small">
            <span className="size-2 shrink-0 rounded-full bg-accent" />{n}
          </span>
        ))}
      </div>
    </div>
  );
}
