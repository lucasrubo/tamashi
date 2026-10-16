'use client';
import { useEffect, useState, type ReactNode } from 'react';
import { useReducedMotionSafe } from '@/lib/useReducedMotionSafe';
import { IslandDemo, type IslandScene } from './IslandDemo';
import { DemoVideo } from './DemoVideo';
import type { TakeId } from '@/lib/media';

// Ciclo: repouso → teclas apertadas → ilha reage → solta → volta.
export function ShortcutDemo({ keys, result, take, children }: { keys: string[]; result: IslandScene; take?: TakeId; children: ReactNode }) {
  const reduced = useReducedMotionSafe();
  const [phase, setPhase] = useState<0 | 1 | 2>(0);
  const shown = reduced ? 2 : phase;

  useEffect(() => {
    if (reduced) return;
    const steps = [900, 500, 2200];
    const t = setTimeout(() => setPhase((p) => ((p + 1) % 3) as 0 | 1 | 2), steps[phase]);
    return () => clearTimeout(t);
  }, [phase, reduced]);

  return (
    <article className="grid gap-6 border-t border-line pt-8 md:grid-cols-2 md:gap-12">
      <div>
        <p className="flex flex-wrap items-center gap-1.5">
          {keys.map((k, i) => (
            <span key={k} className="flex items-center gap-1.5">
              {i > 0 && <span aria-hidden className="text-muted">+</span>}
              <kbd
                className={`inline-flex min-w-9 items-center justify-center rounded-key border px-2.5 py-1.5 font-sans text-small transition-all duration-150 ${
                  shown === 1 ? 'translate-y-0.5 border-accent bg-surface text-accent' : 'border-line bg-surface text-fg shadow-key'
                }`}
              >
                {k}
              </kbd>
            </span>
          ))}
        </p>
        {children}
      </div>
      {take ? (
        <DemoVideo take={take} fallback={<div className="rounded-island bg-surface p-4"><IslandDemo scene={result} /></div>} />
      ) : (
        <div className="rounded-island bg-surface p-4">
          <IslandDemo scene={shown === 2 ? result : { expanded: false }} />
        </div>
      )}
    </article>
  );
}
