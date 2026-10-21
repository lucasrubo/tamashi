'use client';
import { useEffect, useState, type ReactNode } from 'react';
import { motion, AnimatePresence } from 'motion/react';
import { useReducedMotionSafe } from '@/lib/useReducedMotionSafe';
import { ISLAND, SPRING } from '@/lib/tokens';
import { useLang } from '@/lib/i18n-client';

export type IslandScene = { expanded: boolean; tab?: string; content?: ReactNode };

// scene.tab usa o nome em pt; o rótulo segue o idioma da página.
const TABS = ['Apps', 'Pesquisa', 'Controles', 'Bandeja'];
const TAB_LABEL: Record<string, string> = { Pesquisa: 'Search', Controles: 'Controls', Bandeja: 'Tray' };

const { collapsed, expanded, radius } = ISLAND;
const EXPANDED_SIZE = { width: `min(100%, ${expanded.w}px)`, aspectRatio: `${expanded.w} / ${expanded.h}` };

// Decorativa: a ilha recriada nunca carrega informação que o texto ao lado não tenha.
// O espaço da ilha aberta fica reservado para a página não pular quando ela abre.
export function IslandDemo({ scene }: { scene: IslandScene }) {
  const lang = useLang();
  return (
    <div aria-hidden className="grid w-full grid-cols-1 justify-items-center">
      <div className="invisible col-start-1 row-start-1" style={EXPANDED_SIZE} />
      <motion.div
        layout
        transition={SPRING}
        className="col-start-1 row-start-1 flex flex-col self-start overflow-hidden bg-island shadow-island ring-1 ring-island-edge ring-inset"
        style={{
          borderRadius: radius,
          ...(scene.expanded ? EXPANDED_SIZE : { width: collapsed.w, height: collapsed.h }),
        }}
      >
        <div className="flex shrink-0 items-center gap-2 px-3" style={{ height: collapsed.h }}>
          <span className="text-caption text-muted">12:34</span>
          <AnimatePresence>
            {scene.expanded && (
              <motion.div
                initial={{ opacity: 0, y: -4 }} animate={{ opacity: 1, y: 0 }} exit={{ opacity: 0 }}
                transition={{ delay: 0.06, duration: 0.16 }}
                className="ml-4 flex gap-1"
              >
                {TABS.map((t) => (
                  <span key={t} className={`rounded-full px-2.5 py-0.5 text-tab ${t === scene.tab ? 'bg-accent text-bg' : 'text-muted'}`}>{lang === 'en' ? TAB_LABEL[t] ?? t : t}</span>
                ))}
              </motion.div>
            )}
          </AnimatePresence>
        </div>
        <AnimatePresence mode="wait">
          {scene.expanded && (
            <motion.div
              key={scene.tab}
              initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0 }}
              transition={{ delay: 0.1, duration: 0.16 }}
              className="min-h-0 flex-1 p-4"
            >
              {scene.content ?? (
                <div className="grid grid-cols-6 gap-3 sm:grid-cols-8">
                  {Array.from({ length: 16 }, (_, i) => (
                    <div key={i} className="aspect-square rounded-tile bg-island-tile" style={{ opacity: 1 - i * 0.04 }} />
                  ))}
                </div>
              )}
            </motion.div>
          )}
        </AnimatePresence>
      </motion.div>
    </div>
  );
}

export function IslandLoop({ scenes, intervalMs = 2200 }: { scenes: IslandScene[]; intervalMs?: number }) {
  const reduced = useReducedMotionSafe();
  const [i, setI] = useState(0);
  useEffect(() => {
    if (reduced) return;
    const t = setInterval(() => setI((n) => (n + 1) % scenes.length), intervalMs);
    return () => clearInterval(t);
  }, [reduced, scenes.length, intervalMs]);
  return <IslandDemo scene={reduced ? scenes.find((s) => s.expanded) ?? scenes[0] : scenes[i]} />;
}
