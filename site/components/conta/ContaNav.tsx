'use client';
import { useEffect, useState, type ReactNode } from 'react';

export type ItemNav = { id: string; nome: string };

function Icon({ children }: { children: ReactNode }) {
  return (
    <svg viewBox="0 0 24 24" aria-hidden className="size-4.5 shrink-0 fill-none stroke-current" strokeWidth={1.8} strokeLinecap="round" strokeLinejoin="round">
      {children}
    </svg>
  );
}

// Um ícone por seção, no traço dos ícones do menu (components/NavIcons).
const ICONES: Record<string, ReactNode> = {
  licenca: <Icon><path d="M12 3.5 4.5 6.5v5c0 4.5 3.2 8 7.5 9 4.3-1 7.5-4.5 7.5-9v-5z" /><path d="m9 12 2 2 4-4" /></Icon>,
  apoiar: <Icon><path d="M12 20s-7.5-4.6-7.5-10A4.3 4.3 0 0 1 12 7.4 4.3 4.3 0 0 1 19.5 10c0 5.4-7.5 10-7.5 10z" /></Icon>,
  feedbacks: <Icon><path d="M20.5 14.5a2 2 0 0 1-2 2H8l-4.5 4v-15a2 2 0 0 1 2-2h13a2 2 0 0 1 2 2z" /></Icon>,
  contas: <Icon><path d="M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1" /><path d="M14 10a4 4 0 0 0-5.7 0l-3 3a4 4 0 0 0 5.7 5.7l1-1" /></Icon>,
  beta: <Icon><path d="M4.5 12.5h15M4.5 12.5l3-7h9l3 7v5a2 2 0 0 1-2 2h-11a2 2 0 0 1-2-2z" /><path d="M9 15.5h6" /></Icon>,
  sessao: <Icon><path d="M15 4.5h3a2 2 0 0 1 2 2v11a2 2 0 0 1-2 2h-3" /><path d="M10 16.5 14.5 12 10 7.5M14.5 12H4" /></Icon>,
};

// Menu da conta: lista lateral no desktop, pílulas que rolam no celular. Marca a
// seção que está na tela enquanto a página rola.
export function ContaNav({ itens }: { itens: ItemNav[] }) {
  const [atual, setAtual] = useState(itens[0]?.id);

  useEffect(() => {
    const visiveis = new Map<string, number>();
    const obs = new IntersectionObserver((entradas) => {
      for (const e of entradas) visiveis.set(e.target.id, e.isIntersecting ? e.intersectionRatio : 0);
      const melhor = itens.map((i) => i.id).find((id) => (visiveis.get(id) ?? 0) > 0);
      if (melhor) setAtual(melhor);
    }, { rootMargin: '-20% 0px -55% 0px', threshold: [0, 0.01, 0.5, 1] });
    for (const i of itens) {
      const el = document.getElementById(i.id);
      if (el) obs.observe(el);
    }
    return () => obs.disconnect();
  }, [itens]);

  return (
    <nav aria-label="Conta" className="-mx-4 overflow-x-auto px-4 [scrollbar-width:none] md:mx-0 md:overflow-visible md:px-0">
      <ul className="flex gap-1.5 md:flex-col md:gap-0.5">
        {itens.map((i) => {
          const ativo = i.id === atual;
          return (
            <li key={i.id} className="shrink-0">
              <a
                href={`#${i.id}`}
                aria-current={ativo ? 'location' : undefined}
                onClick={() => setAtual(i.id)}
                className={`flex items-center gap-2.5 rounded-full px-3.5 py-2 text-small font-medium whitespace-nowrap transition-colors md:rounded-tile ${ativo ? 'bg-fg/8 text-fg' : 'text-muted hover:bg-fg/5 hover:text-fg'}`}
              >
                {ICONES[i.id]}
                {i.nome}
                {ativo && <span aria-hidden className="ml-auto hidden h-4 w-0.5 rounded-full bg-accent md:block" />}
              </a>
            </li>
          );
        })}
      </ul>
    </nav>
  );
}
