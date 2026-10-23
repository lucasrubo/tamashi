import { HOME } from '@/content/home';
import type { Lang } from '@/lib/i18n';

// A tela "Organizar widgets" em miniatura: o mapa da tela em cima, a lista embaixo, e a Notas no meio
// do arraste para a borda direita (a zona válida acende). Ilustração da tela que vem por aí.
export function OrganizarWidgets({ lang }: { lang: Lang }) {
  const { JEITO } = HOME[lang];
  return (
    <div aria-hidden className="rounded-island bg-island p-4 shadow-island ring-1 ring-island-edge ring-inset">
      <div className="relative aspect-[16/8] rounded-tile bg-surface ring-1 ring-line">
        <span className="absolute top-2 left-1/2 h-3 w-20 -translate-x-1/2 rounded-full bg-bg ring-1 ring-island-edge" />
        <span className="absolute bottom-2 left-1/2 h-4 w-28 -translate-x-1/2 rounded-[6px] bg-bg ring-1 ring-island-edge" />
        <span className="absolute top-1/2 right-2 h-1/2 w-6 -translate-y-1/2 rounded-[6px] border border-dashed border-accent bg-accent/10" />
        <span className="absolute top-[42%] right-10 rotate-[-4deg] rounded-full bg-accent px-3 py-1 text-caption font-medium text-bg shadow-island">
          {JEITO.widgets[3].nome}
        </span>
      </div>
      <ul className="mt-3 grid gap-1">
        {JEITO.widgets.map((w, i) => (
          <li key={w.nome} className={`flex items-center gap-3 rounded-tile px-3 py-2 ${i === 3 ? 'opacity-40' : ''}`}>
            <span className="grid w-3 gap-0.5 text-muted">
              {Array.from({ length: 3 }, (_, k) => <span key={k} className="h-px bg-current" />)}
            </span>
            <span className="flex-1 text-small">{w.nome}</span>
            <span className="text-caption text-muted">{w.onde}</span>
          </li>
        ))}
      </ul>
    </div>
  );
}
