'use client';
import { useEffect, useRef, type CSSProperties, type PointerEvent, type ReactNode } from 'react';
import { useReducedMotionSafe } from '@/lib/useReducedMotionSafe';
import { PALETTES, type Rgb } from '@/lib/soul/palettes';

const CELL = 16;
const FADE_MS = 900;

// As cores do fogo da Tama (lib/soul/palettes): o miolo e a borda de cada humor.
const hex = (c: Rgb) => `#${c.map((v) => Math.round(v * 255).toString(16).padStart(2, '0')).join('')}`;
export const TAMA = {
  azul: hex(PALETTES.blue.mid), azulFundo: hex(PALETTES.blue.cool),
  roxo: hex(PALETTES.purple.mid), roxoFundo: hex(PALETTES.purple.cool),
  vermelho: hex(PALETTES.red.mid), gelo: hex(PALETTES.white.mid),
};
const CORES = [TAMA.azul, TAMA.roxo, TAMA.vermelho, TAMA.gelo];

// As células da grade por onde o cursor passa acendem numa cor do tema e apagam devagar.
// Ocupa o pai inteiro (que precisa de position) e não pega cliques.
export function PixelRastro({ className = '' }: { className?: string }) {
  const canvas = useRef<HTMLCanvasElement>(null);
  const reduced = useReducedMotionSafe();

  useEffect(() => {
    const c = canvas.current;
    if (!c || reduced || !window.matchMedia('(pointer: fine)').matches) return;
    const ctx = c.getContext('2d');
    if (!ctx) return;
    const acesas = new Map<string, { x: number; y: number; t: number; cor: string }>();
    let raf = 0;
    let ultima: string | null = null;

    const medir = () => {
      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      c.width = c.clientWidth * dpr;
      c.height = c.clientHeight * dpr;
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    };
    const desenhar = () => {
      const agora = performance.now();
      ctx.clearRect(0, 0, c.clientWidth, c.clientHeight);
      for (const [k, p] of acesas) {
        const vida = 1 - (agora - p.t) / FADE_MS;
        if (vida <= 0) { acesas.delete(k); continue; }
        ctx.globalAlpha = vida * 0.55;
        ctx.fillStyle = p.cor;
        ctx.fillRect(p.x * CELL + 1, p.y * CELL + 1, CELL - 1, CELL - 1);
      }
      raf = acesas.size ? requestAnimationFrame(desenhar) : 0;
    };
    const mover = (e: globalThis.PointerEvent) => {
      const r = c.getBoundingClientRect();
      const x = Math.floor((e.clientX - r.left) / CELL);
      const y = Math.floor((e.clientY - r.top) / CELL);
      if (x < 0 || y < 0 || x * CELL > r.width || y * CELL > r.height) return;
      const k = `${x},${y}`;
      if (k === ultima) return;
      ultima = k;
      acesas.set(k, { x, y, t: performance.now(), cor: CORES[(x + y) % CORES.length] });
      if (!raf) raf = requestAnimationFrame(desenhar);
    };

    medir();
    const ro = new ResizeObserver(medir);
    ro.observe(c);
    window.addEventListener('pointermove', mover, { passive: true });
    return () => {
      ro.disconnect();
      window.removeEventListener('pointermove', mover);
      cancelAnimationFrame(raf);
    };
  }, [reduced]);

  return <canvas ref={canvas} aria-hidden className={`pointer-events-none absolute inset-0 size-full ${className}`} />;
}

// Os blocos de pixel coloridos nos cantos das seções.
export function PixelCanto({ lado, className = '' }: { lado: 'esquerda' | 'direita'; className?: string }) {
  const blocos = lado === 'esquerda'
    ? [[0, 0, TAMA.gelo], [1, 0, TAMA.azul], [0, 1, TAMA.azulFundo]]
    : [[1, 0, TAMA.vermelho], [0, 1, TAMA.roxoFundo], [1, 1, TAMA.roxo]];
  return (
    <svg aria-hidden viewBox="0 0 16 16" className={`size-4 ${className}`}>
      {blocos.map(([x, y, cor]) => <rect key={`${x}${y}`} x={Number(x) * 8} y={Number(y) * 8} width="8" height="8" fill={String(cor)} />)}
    </svg>
  );
}

// A linha colorida em segmentos que separa as faixas da página, de ponta a ponta.
export function LinhaCores({ className = '' }: { className?: string }) {
  const cores = [TAMA.azulFundo, TAMA.azul, TAMA.gelo, TAMA.roxo, TAMA.vermelho, TAMA.roxoFundo];
  return (
    <div aria-hidden className={`relative left-1/2 flex h-0.5 w-sangria -translate-x-1/2 ${className}`}>
      {cores.map((c, i) => <span key={i} className="flex-1" style={{ background: c }} />)}
    </div>
  );
}

// Card que acende onde o cursor está: um brilho no fundo e outro na borda.
export function CardLuz({ children, className = '' }: { children: ReactNode; className?: string }) {
  const mover = (e: PointerEvent<HTMLDivElement>) => {
    const r = e.currentTarget.getBoundingClientRect();
    e.currentTarget.style.setProperty('--luz-x', `${e.clientX - r.left}px`);
    e.currentTarget.style.setProperty('--luz-y', `${e.clientY - r.top}px`);
  };
  return (
    <div
      onPointerMove={mover}
      className={`group/luz relative isolate overflow-hidden rounded-island border border-line bg-surface ${className}`}
      style={{ '--luz-x': '50%', '--luz-y': '0px' } as CSSProperties}
    >
      <div aria-hidden className="pointer-events-none absolute inset-0 -z-10 opacity-0 transition-opacity duration-300 group-hover/luz:opacity-100"
        style={{ background: 'radial-gradient(420px circle at var(--luz-x) var(--luz-y), color-mix(in srgb, var(--accent) 10%, transparent), transparent 60%)' }} />
      <div aria-hidden className="pointer-events-none absolute inset-0 rounded-[inherit] opacity-0 transition-opacity duration-300 group-hover/luz:opacity-100"
        style={{
          padding: 1,
          background: 'radial-gradient(260px circle at var(--luz-x) var(--luz-y), color-mix(in srgb, var(--accent) 60%, transparent), transparent 70%)',
          mask: 'linear-gradient(#000 0 0) content-box exclude, linear-gradient(#000 0 0)',
        }} />
      {children}
    </div>
  );
}
