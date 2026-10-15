'use client';
import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { useLayoutEffect, useRef, useState } from 'react';
import { motion } from 'motion/react';
import { FRAME, ISLAND, SPRING } from '@/lib/tokens';
import { useReducedMotionSafe } from '@/lib/useReducedMotionSafe';

const NAV = [
  { href: '/recursos', label: 'Recursos' },
  { href: '/atalhos', label: 'Atalhos' },
  { href: '/versoes', label: 'Versões' },
  { href: '/feedback', label: 'Feedback' },
];

const { thickness: T, radius: R, fillet: S, islandRadius: IR } = FRAME;

type Box = { w: number; h: number; x0: number; x1: number; yb: number };

// O buraco da moldura com o encaixe da ilha no topo, como no shader do app:
// curvas côncavas ligando a moldura à ilha e cantos arredondados embaixo dela.
function holePath({ w, h, x0, x1, yb }: Box) {
  const r = Math.min(IR, (yb - T - S));
  return [
    `M${T + R},${T}`,
    `H${x0 - S}`, `A${S},${S} 0 0 1 ${x0},${T + S}`,
    `V${yb - r}`, `A${r},${r} 0 0 0 ${x0 + r},${yb}`,
    `H${x1 - r}`, `A${r},${r} 0 0 0 ${x1},${yb - r}`,
    `V${T + S}`, `A${S},${S} 0 0 1 ${x1 + S},${T}`,
    `H${w - T - R}`, `A${R},${R} 0 0 1 ${w - T},${T + R}`,
    `V${h - T - R}`, `A${R},${R} 0 0 1 ${w - T - R},${h - T}`,
    `H${T + R}`, `A${R},${R} 0 0 1 ${T},${h - T - R}`,
    `V${T + R}`, `A${R},${R} 0 0 1 ${T + R},${T}`,
    'Z',
  ].join(' ');
}

// A ilha nasce recolhida e abre na mola do app; as abas entram em cascata
// (contentDelayMs 60, contentStaggerMs 40, contentFadeMs 160 em config/tokens.json).
const FADE = (i: number) => ({ delay: 0.06 + i * 0.04, duration: 0.16 });

export function SiteHeader() {
  const island = useRef<HTMLElement>(null);
  const content = useRef<HTMLDivElement>(null);
  const [box, setBox] = useState<Box | null>(null);
  const [size, setSize] = useState<{ w: number; h: number } | null>(null);
  const pathname = usePathname();
  const reduced = useReducedMotionSafe();

  // Tamanho final da ilha, pelo conteúdo; é ele que reserva o espaço da página.
  useLayoutEffect(() => {
    const el = content.current;
    if (!el) return;
    const measure = () => {
      const s = { w: el.offsetWidth, h: el.offsetHeight + T };
      setSize(s);
      document.documentElement.style.setProperty('--island-bottom', `${s.h}px`);
    };
    measure();
    const ro = new ResizeObserver(measure);
    ro.observe(el);
    return () => ro.disconnect();
  }, []);

  // A moldura acompanha a ilha quadro a quadro enquanto a mola anda.
  useLayoutEffect(() => {
    const el = island.current;
    if (!el) return;
    const measure = () => {
      const r = el.getBoundingClientRect();
      setBox({ w: window.innerWidth, h: window.innerHeight, x0: r.left, x1: r.right, yb: r.bottom });
    };
    measure();
    const ro = new ResizeObserver(measure);
    ro.observe(el);
    window.addEventListener('resize', measure);
    return () => { ro.disconnect(); window.removeEventListener('resize', measure); };
  }, []);

  const hole = box && holePath(box);
  const at = (i: number) => (reduced ? { duration: 0 } : FADE(i));

  return (
    <>
      {box && hole && (
        <svg aria-hidden className="pointer-events-none fixed inset-0 z-40" width={box.w} height={box.h}>
          <path d={`M0,0 H${box.w} V${box.h} H0 Z ${hole}`} fillRule="evenodd" className="fill-frame" />
          <path d={hole} fill="none" strokeWidth={2} className="stroke-frame-edge" />
        </svg>
      )}
      <motion.header
        ref={island}
        initial={{ width: ISLAND.collapsed.w, height: ISLAND.collapsed.h + T }}
        animate={size ? { width: size.w, height: size.h } : undefined}
        transition={reduced ? { duration: 0 } : SPRING}
        className="fixed left-1/2 top-0 z-50 -translate-x-1/2 overflow-hidden bg-frame"
        style={{ borderBottomLeftRadius: IR, borderBottomRightRadius: IR }}
      >
        <div
          ref={content}
          className="absolute left-1/2 top-0 flex w-max max-w-[calc(100vw-3.5rem)] -translate-x-1/2 flex-wrap items-center justify-center gap-x-4 gap-y-1.5 px-3 py-2"
          style={{ paddingTop: T + 8 }}
        >
          <motion.div initial={{ opacity: 0, y: -6 }} animate={{ opacity: 1, y: 0 }} transition={at(0)}>
            <Link href="/" className="block px-2 font-semibold">Tamashi</Link>
          </motion.div>
          <nav aria-label="Principal" className="flex flex-wrap items-center justify-center gap-1 text-small sm:gap-1.5">
            {NAV.map((n, i) => {
              const current = pathname.startsWith(n.href);
              return (
                <motion.div key={n.href} initial={{ opacity: 0, y: -6 }} animate={{ opacity: 1, y: 0 }} transition={at(i + 1)}>
                  <Link
                    href={n.href}
                    aria-current={current ? 'page' : undefined}
                    className={`relative block rounded-full px-2.5 py-1 sm:px-3 transition-colors ${current ? 'font-semibold text-accent' : 'text-muted hover:bg-fg/6 hover:text-fg'}`}
                  >
                    {current && (
                      <motion.span
                        layoutId="aba-atual"
                        transition={reduced ? { duration: 0 } : SPRING}
                        className="absolute inset-0 -z-10 rounded-full bg-accent/18"
                      />
                    )}
                    {n.label}
                  </Link>
                </motion.div>
              );
            })}
            <motion.div initial={{ opacity: 0, y: -6 }} animate={{ opacity: 1, y: 0 }} transition={at(NAV.length + 1)}>
              <Link href="/#lista" className="ml-1.5 block whitespace-nowrap rounded-full bg-accent px-3 py-1 font-medium text-bg">Entrar na lista</Link>
            </motion.div>
          </nav>
        </div>
      </motion.header>
    </>
  );
}
