'use client';
import { useEffect, useRef, type ReactNode } from 'react';
import { usePathname } from 'next/navigation';
import * as ScrollArea from '@radix-ui/react-scroll-area';
import { FRAME } from '@/lib/tokens';

// A página rola só dentro da moldura, como a área de trabalho dentro da borda do app.
export function SiteScroll({ children }: { children: ReactNode }) {
  const viewport = useRef<HTMLDivElement>(null);
  const pathname = usePathname();

  // A rolagem é do viewport, não da janela, e o Next mede pela janela:
  // cada página nova começa no topo ou na âncora do link.
  useEffect(() => {
    const hash = decodeURIComponent(window.location.hash.slice(1));
    const target = hash && document.getElementById(hash);
    if (target) requestAnimationFrame(() => target.scrollIntoView());
    else viewport.current?.scrollTo({ top: 0 });
  }, [pathname]);

  return (
    <ScrollArea.Root
      type="scroll"
      scrollHideDelay={700}
      className="overflow-hidden"
      // O Root traz position: relative inline; fixed precisa vir por style.
      style={{ position: 'fixed', inset: FRAME.thickness, borderRadius: FRAME.radius }}
    >
      <ScrollArea.Viewport
        ref={viewport}
        className="size-full [&>div]:block!"
        style={{ scrollPaddingTop: `calc(var(--island-bottom, 64px) + 1rem)` }}
      >
        <div style={{ paddingTop: `calc(var(--island-bottom, 64px) - ${FRAME.thickness}px)`, paddingBottom: 'var(--dock-height, 0px)' }}>{children}</div>
      </ScrollArea.Viewport>
      <ScrollArea.Scrollbar
        orientation="vertical"
        className="z-50 flex w-2.5 touch-none select-none p-0.5 transition-opacity duration-300 data-[state=hidden]:opacity-0"
        style={{ paddingTop: FRAME.radius, paddingBottom: `calc(${FRAME.radius}px + var(--dock-height, 0px))` }}
      >
        <ScrollArea.Thumb className="relative flex-1 rounded-full bg-fg/20 transition-colors hover:bg-fg/40 before:absolute before:top-1/2 before:left-1/2 before:size-full before:min-h-11 before:min-w-11 before:-translate-1/2" />
      </ScrollArea.Scrollbar>
    </ScrollArea.Root>
  );
}
