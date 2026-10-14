'use client';
import { useEffect, useState, type ReactNode } from 'react';
import { motion, AnimatePresence } from 'motion/react';
import { useReducedMotionSafe } from '@/lib/useReducedMotionSafe';
import { ISLAND, SPRING } from '@/lib/tokens';

export type IslandScene = { expanded: boolean; tab?: string; content?: ReactNode };

const TABS = ['Apps', 'Pesquisa', 'Controles', 'Bandeja'];

export function IslandDemo({ scene }: { scene: IslandScene }) {
  const { collapsed, expanded, radius } = ISLAND;
  return (
    <div className="flex w-full justify-center">
      <motion.div
        layout
        transition={SPRING}
        className="relative overflow-hidden border border-white/5 bg-[#0e0e12] shadow-2xl shadow-black/70"
        style={{
          borderRadius: radius,
          width: scene.expanded ? `min(100%, ${expanded.w}px)` : collapsed.w,
          height: scene.expanded ? `min(55vw, ${expanded.h}px)` : collapsed.h,
        }}
      >
        <div className="flex h-[34px] items-center gap-2 px-3">
          <span className="text-xs text-muted">12:34</span>
          <AnimatePresence>
            {scene.expanded && (
              <motion.div
                initial={{ opacity: 0, y: -4 }} animate={{ opacity: 1, y: 0 }} exit={{ opacity: 0 }}
                transition={{ delay: 0.06, duration: 0.16 }}
                className="ml-4 flex gap-1"
              >
                {TABS.map((t) => (
                  <span key={t} className={`rounded-full px-2.5 py-0.5 text-[11px] ${t === scene.tab ? 'bg-accent text-bg' : 'text-muted'}`}>{t}</span>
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
              className="h-[calc(100%-34px)] p-4"
            >
              {scene.content ?? <PlaceholderGrid />}
            </motion.div>
          )}
        </AnimatePresence>
      </motion.div>
    </div>
  );
}

function PlaceholderGrid() {
  return (
    <div className="grid h-full grid-cols-6 gap-3 sm:grid-cols-8">
      {Array.from({ length: 16 }, (_, i) => (
        <div key={i} className="aspect-square rounded-xl bg-white/[0.04]" style={{ opacity: 1 - i * 0.04 }} />
      ))}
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
