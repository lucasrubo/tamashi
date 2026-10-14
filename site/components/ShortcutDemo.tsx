'use client';
import { useEffect, useState } from 'react';
import { useReducedMotionSafe } from '@/lib/useReducedMotionSafe';
import { Keycap } from './Keycap';
import { IslandDemo, type IslandScene } from './IslandDemo';

// Ciclo: repouso → teclas apertadas → ilha reage → solta → volta.
export function ShortcutDemo({ keys, result }: { keys: string[]; result: IslandScene }) {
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
    <div className="flex flex-col items-center gap-5 rounded-[22px] border border-line bg-surface/50 p-5">
      <div className="flex min-h-[200px] w-full items-start justify-center">
        <IslandDemo scene={shown === 2 ? result : { expanded: false }} />
      </div>
      <div className="flex items-center gap-1.5">
        {keys.map((k, i) => (
          <span key={k} className="flex items-center gap-1.5">
            {i > 0 && <span className="text-muted">+</span>}
            <Keycap pressed={shown === 1}>{k}</Keycap>
          </span>
        ))}
      </div>
    </div>
  );
}
