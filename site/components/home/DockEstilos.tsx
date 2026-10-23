import { HOME, type EstiloDock } from '@/content/home';
import type { Lang } from '@/lib/i18n';

// Papéis de parede suaves, um por miniatura, para o estilo da dock aparecer contra fundos diferentes.
const FUNDOS = [
  'linear-gradient(135deg, #2b3a55 0%, #6b5a7a 55%, #c9967a 100%)',
  'linear-gradient(160deg, #1e2a2a 0%, #3c5b52 60%, #8fb39a 100%)',
  'linear-gradient(140deg, #8aa4c8 0%, #c6c9d8 50%, #e8d8c8 100%)',
  'linear-gradient(150deg, #241c2e 0%, #4a2f4f 50%, #a0587a 100%)',
  'linear-gradient(130deg, #0f2236 0%, #1f4a6e 55%, #5fa0c0 100%)',
  'linear-gradient(145deg, #3a2a20 0%, #7a5236 55%, #d4a46a 100%)',
];

const ESTILO: Record<EstiloDock['estilo'], { dock: string; icone: string }> = {
  vidro: { dock: 'bg-[rgb(255_255_255/0.16)] ring-1 ring-[rgb(255_255_255/0.28)] backdrop-blur-md', icone: 'bg-[rgb(255_255_255/0.55)]' },
  escura: { dock: 'bg-island/90 ring-1 ring-island-edge', icone: 'bg-island-tile ring-1 ring-island-edge' },
  clara: { dock: 'bg-fg/90', icone: 'bg-bg/25' },
  moldura: { dock: 'bg-frame', icone: 'bg-island-tile ring-1 ring-island-edge' },
};

function Dock({ d }: { d: EstiloDock }) {
  const s = ESTILO[d.estilo];
  const lateral = d.borda === 'esquerda';
  const inteira = d.forma === 'inteira';
  const presa = d.estilo === 'moldura';
  const lugar = lateral
    ? 'left-1.5 top-1/2 -translate-y-1/2 flex-col'
    : inteira
      ? 'inset-x-0 bottom-0'
      : presa
        ? 'bottom-0 left-1/2 -translate-x-1/2'
        : 'bottom-2 left-1/2 -translate-x-1/2';
  const forma = inteira ? 'justify-center' : presa ? 'rounded-t-[12px]' : 'rounded-[12px]';
  return (
    <div className={`absolute flex gap-1 p-1 sm:gap-1.5 sm:p-2 ${lugar} ${forma} ${s.dock}`}>
      {Array.from({ length: 5 }, (_, i) => (
        <span key={i} className="relative size-3.5 rounded-[5px] sm:size-6">
          <span className={`absolute inset-0 rounded-[5px] sm:rounded-[7px] ${i === 1 ? 'bg-accent' : s.icone}`} />
          {/* O pontinho de janela aberta, na cor de destaque. */}
          {i < 3 && <span className={`absolute size-0.5 rounded-full bg-accent ${lateral ? '-right-1 top-1/2' : '-bottom-1 left-1/2'}`} />}
        </span>
      ))}
    </div>
  );
}

// Seis miniaturas de área de trabalho, cada uma com a ilha no topo e uma dock de outro jeito.
// Ilustração: as docks ainda não existem no app, então nada aqui finge ser print.
export function DockEstilos({ lang }: { lang: Lang }) {
  const { JEITO } = HOME[lang];
  return (
    <ul className="grid grid-cols-2 gap-x-4 gap-y-6 lg:grid-cols-3 lg:gap-x-6">
      {JEITO.docks.map((d, i) => (
        <li key={d.nome}>
          <div
            aria-hidden
            className={`relative aspect-[16/10] overflow-hidden rounded-tile ${d.estilo === 'moldura' ? 'ring-[5px] ring-frame ring-inset' : 'ring-1 ring-island-edge'}`}
            style={{ background: FUNDOS[i % FUNDOS.length] }}
          >
            <span className="absolute top-1.5 left-1/2 h-2.5 w-14 -translate-x-1/2 rounded-full bg-island" />
            <Dock d={d} />
          </div>
          <p className="mt-2.5 text-small">{d.nome}</p>
        </li>
      ))}
    </ul>
  );
}
