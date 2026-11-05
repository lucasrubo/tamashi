'use client';
import { useEffect, useRef, useState, useSyncExternalStore } from 'react';
import { Soul } from '@/components/Soul';
import { useReducedMotionSafe } from '@/lib/useReducedMotionSafe';
import { mediaFor } from '@/lib/media';
import { useLang } from '@/lib/i18n-client';
import { LinhaCores, PixelCanto, PixelRastro } from './Pixels';

// Os capítulos do filme do hero, em segundos (site/videos/src/videos/hero/cues.ts: 1 compasso = 2 s).
// A abertura entra na Pesquisa e o fecho nos Widgets.
const CAPITULOS = [
  { de: 0, ate: 8, nome: { pt: 'Pesquisa', en: 'Search' } },
  { de: 8, ate: 12, nome: { pt: 'Apps', en: 'Apps' } },
  { de: 12, ate: 16, nome: { pt: 'Controles', en: 'Controls' } },
  { de: 16, ate: 22, nome: { pt: 'Claude', en: 'Claude' } },
  { de: 22, ate: 26, nome: { pt: 'Temas', en: 'Themes' } },
  { de: 26, ate: 34, nome: { pt: 'Widgets', en: 'Widgets' } },
] as const;

const T = {
  pt: { pausar: 'Pausar o filme', tocar: 'Tocar o filme', capitulos: 'Capítulos do filme', alma: 'A Tama, a alma do Tamashi' },
  en: { pausar: 'Pause the film', tocar: 'Play the film', capitulos: 'Film chapters', alma: 'Tama, Tamashi’s soul' },
};

const NARROW = '(max-width: 639.98px)';
const WIDE = '(min-width: 640px)';
function subscribeNarrow(onChange: () => void) {
  const q = window.matchMedia(NARROW);
  q.addEventListener('change', onChange);
  return () => q.removeEventListener('change', onChange);
}

type Variant = { webm: string; mp4: string; poster: string };

// O filme num card, com a Tama espiando por trás e os capítulos embaixo, como abas que avançam.
export function HeroFilme({ narrow }: { narrow: Variant }) {
  const lang = useLang();
  const t = T[lang];
  const media = mediaFor('hero', lang);
  const reduced = useReducedMotionSafe();
  const video = useRef<HTMLVideoElement>(null);
  const barra = useRef<HTMLSpanElement>(null);
  const mascote = useRef<HTMLDivElement>(null);
  const [atual, setAtual] = useState(0);
  const [tocando, setTocando] = useState(true);
  const estreito = useSyncExternalStore(subscribeNarrow, () => window.matchMedia(NARROW).matches, () => false);

  useEffect(() => {
    const v = video.current;
    if (!v) return;
    // onPause acerta o botão.
    if (reduced) v.pause(); else v.play().catch(() => v.pause());
  }, [reduced]);

  // O capítulo e a barra dele seguem o tempo do vídeo, quadro a quadro.
  useEffect(() => {
    let raf = 0;
    const passo = () => {
      const v = video.current;
      if (v) {
        const i = Math.max(0, CAPITULOS.findIndex((c) => v.currentTime < c.ate));
        setAtual((a) => (a === i ? a : i));
        const c = CAPITULOS[i];
        if (barra.current) barra.current.style.transform = `scaleX(${Math.min(1, (v.currentTime - c.de) / (c.ate - c.de))})`;
      }
      raf = requestAnimationFrame(passo);
    };
    raf = requestAnimationFrame(passo);
    return () => cancelAnimationFrame(raf);
  }, []);

  // A Tama olha para o cursor: inclina e escorrega um pouco na direção dele.
  useEffect(() => {
    const m = mascote.current;
    if (!m || reduced) return;
    const mover = (e: PointerEvent) => {
      const r = m.getBoundingClientRect();
      const dx = Math.max(-1, Math.min(1, (e.clientX - (r.left + r.width / 2)) / (window.innerWidth / 2)));
      m.style.transform = `translateX(${dx * 14}px) rotate(${dx * 6}deg)`;
    };
    window.addEventListener('pointermove', mover, { passive: true });
    return () => window.removeEventListener('pointermove', mover);
  }, [reduced]);

  const alternar = () => {
    const v = video.current;
    if (!v) return;
    if (v.paused) v.play().then(() => setTocando(true)).catch(() => {});
    else { v.pause(); setTocando(false); }
  };
  const irPara = (i: number) => {
    const v = video.current;
    if (!v) return;
    v.currentTime = CAPITULOS[i].de;
    setAtual(i);
    if (v.paused && !reduced) v.play().then(() => setTocando(true)).catch(() => {});
  };

  return (
    <div className="relative">
      <div ref={mascote} className="relative z-0 mx-auto -mb-5 h-48 w-24 transition-transform duration-500 ease-out sm:-mb-6 sm:h-60 sm:w-30">
        <Soul budget="lite" cycle={['calm', 'happy', 'thinking']} interactive label={t.alma} className="size-full" />
      </div>

      <div className="relative left-1/2 z-10 w-sangria -translate-x-1/2 bg-bg bg-pixels pb-10">
        <LinhaCores />
        <PixelRastro />
        <PixelCanto lado="esquerda" className="absolute top-5 left-5" />
        <PixelCanto lado="direita" className="absolute top-5 right-5" />

        <div className="relative mx-auto max-w-page px-4 pt-14 sm:px-6">
          <div className="overflow-hidden rounded-island border border-line bg-frame shadow-island">
            <div className="flex">
              <span aria-hidden className="w-1 shrink-0 bg-accent" />
              {media && (
                <video
                  ref={video}
                  className="block aspect-[4/5] w-full bg-frame object-cover sm:aspect-video"
                  poster={estreito ? narrow.poster : media.poster}
                  aria-label={media.alt}
                  autoPlay={!reduced} loop muted playsInline preload="auto"
                  onPlay={() => setTocando(true)} onPause={() => setTocando(false)}
                >
                  <source src={media.webm} type="video/webm" media={WIDE} />
                  <source src={media.mp4} type="video/mp4" media={WIDE} />
                  <source src={narrow.webm} type="video/webm" />
                  <source src={narrow.mp4} type="video/mp4" />
                </video>
              )}
            </div>
          </div>

          <div className="mt-8 flex items-center justify-center gap-2">
            <div role="tablist" aria-label={t.capitulos} className="flex min-w-0 gap-1.5 overflow-x-auto [scrollbar-width:none]">
              {CAPITULOS.map((c, i) => (
                <button
                  key={c.de} type="button" role="tab" aria-selected={i === atual} onClick={() => irPara(i)}
                  className={`relative shrink-0 overflow-hidden rounded-full border px-4 py-2 text-small font-medium transition-colors ${i === atual ? 'border-line bg-surface text-fg' : 'border-transparent bg-fg/5 text-muted hover:text-fg'}`}
                >
                  {c.nome[lang]}
                  {i === atual && <span ref={barra} aria-hidden className="absolute inset-x-0 bottom-0 h-0.5 origin-left bg-accent" style={{ transform: 'scaleX(0)' }} />}
                </button>
              ))}
            </div>
            <button
              type="button" onClick={alternar} aria-label={tocando ? t.pausar : t.tocar}
              className="grid size-9 shrink-0 place-items-center rounded-full border border-line bg-surface text-fg transition-colors hover:border-accent"
            >
              {tocando
                ? <svg viewBox="0 0 16 16" aria-hidden className="size-3.5 fill-current"><rect x="3.5" y="2.5" width="3" height="11" rx="1" /><rect x="9.5" y="2.5" width="3" height="11" rx="1" /></svg>
                : <svg viewBox="0 0 16 16" aria-hidden className="ml-0.5 size-3.5 fill-current"><path d="M4.5 2.9v10.2a.8.8 0 0 0 1.2.7l8-5.1a.8.8 0 0 0 0-1.4l-8-5.1a.8.8 0 0 0-1.2.7Z" /></svg>}
            </button>
          </div>
        </div>
      </div>
    </div>
  );
}
