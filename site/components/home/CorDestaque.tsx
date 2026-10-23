'use client';
import { useState } from 'react';
import { THEMES, DEFAULT_THEME, type ThemeName } from '@/lib/tokens';
import { HOME } from '@/content/home';
import type { Lang } from '@/lib/i18n';

// As cinco cores do app. Escolher uma troca o data-theme da página, como a Config faz na ilha.
// Não fica gravado: é para experimentar, a página volta ao branco na próxima visita.
export function CorDestaque({ lang }: { lang: Lang }) {
  const { JEITO } = HOME[lang];
  // Na primeira carga o layout vem no padrão; voltando à home pelo menu, a cor escolhida continua.
  const [atual, setAtual] = useState<ThemeName>(() => {
    const t = typeof document === 'undefined' ? null : document.documentElement.getAttribute('data-theme');
    return t && t in THEMES ? (t as ThemeName) : DEFAULT_THEME;
  });

  function escolher(t: ThemeName) {
    document.documentElement.setAttribute('data-theme', t);
    setAtual(t);
  }

  return (
    <>
      <div role="group" aria-label={JEITO.corTitulo} className="flex flex-wrap gap-3">
        {(Object.keys(THEMES) as ThemeName[]).map((t) => (
          <button
            key={t}
            type="button"
            aria-pressed={atual === t}
            aria-label={JEITO.cores[t]}
            title={JEITO.cores[t]}
            onClick={() => escolher(t)}
            className={`grid size-11 place-items-center rounded-full ring-2 transition-[box-shadow] ${atual === t ? 'ring-fg' : 'ring-transparent hover:ring-line'}`}
          >
            <span className="size-7 rounded-full" style={{ background: THEMES[t] }} />
          </button>
        ))}
      </div>
      {/* A barra de abas da ilha, para ver a cor onde ela aparece no app. */}
      <div aria-hidden className="mt-8 inline-flex items-center gap-2 rounded-island bg-island px-3 py-2 shadow-island ring-1 ring-island-edge ring-inset">
        <span className="mr-3 text-caption text-muted">12:34</span>
        {JEITO.abas.map((a, i) => (
          <span key={a} className={`rounded-full px-2.5 py-0.5 text-tab ${i === 0 ? 'bg-accent text-bg' : 'text-muted'}`}>{a}</span>
        ))}
      </div>
    </>
  );
}
