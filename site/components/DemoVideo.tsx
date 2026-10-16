'use client';
import { useEffect, useRef, useState, type ReactNode } from 'react';
import { useReducedMotionSafe } from '@/lib/useReducedMotionSafe';
import { mediaFor, type TakeId } from '@/lib/media';

// priority (hero): toca sozinho em loop. Os demais começam parados na capa com um
// botão de play: a ilha recolhida quase não mexe, e tocar sozinho parecia imagem parada.
export function DemoVideo({ take, fallback, priority = false }: { take: TakeId; fallback: ReactNode; priority?: boolean }) {
  const media = mediaFor(take);
  const reduced = useReducedMotionSafe();
  const ref = useRef<HTMLVideoElement>(null);
  const [playing, setPlaying] = useState(false);

  useEffect(() => {
    const v = ref.current;
    if (!priority || !v) return;
    if (reduced) {
      v.pause();
      v.currentTime = 0;
    } else {
      v.play().catch(() => {});
    }
  }, [priority, reduced]);

  if (!media) return <>{fallback}</>;

  if (priority) {
    return (
      <video
        ref={ref}
        className="aspect-video w-full rounded-island bg-surface object-cover"
        poster={media.poster}
        aria-label={media.alt}
        autoPlay={!reduced} loop={!reduced} controls={reduced} muted playsInline
        preload="auto"
      >
        <source src={media.webm} type="video/webm" />
        <source src={media.mp4} type="video/mp4" />
      </video>
    );
  }

  const toggle = () => {
    const v = ref.current;
    if (!v) return;
    if (v.paused) v.play().catch(() => {});
    else v.pause();
  };

  return (
    <div className="group relative">
      <video
        ref={ref}
        className="aspect-video w-full cursor-pointer rounded-island bg-surface object-cover"
        poster={media.poster}
        aria-label={media.alt}
        muted playsInline preload="none"
        onClick={toggle}
        onPlay={() => setPlaying(true)}
        onPause={() => setPlaying(false)}
        onEnded={() => setPlaying(false)}
      >
        <source src={media.webm} type="video/webm" />
        <source src={media.mp4} type="video/mp4" />
      </video>
      {!playing && (
        <button
          type="button"
          onClick={toggle}
          aria-label={`Tocar: ${media.alt}`}
          className="absolute inset-0 m-auto flex size-16 items-center justify-center rounded-full bg-fg/90 text-bg shadow-lg transition-transform group-hover:scale-105 focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-accent"
        >
          <svg viewBox="0 0 24 24" aria-hidden className="ml-1 size-7 fill-current"><path d="M8 5.5v13a1 1 0 0 0 1.5.86l10.5-6.5a1 1 0 0 0 0-1.72L9.5 4.64A1 1 0 0 0 8 5.5Z" /></svg>
        </button>
      )}
    </div>
  );
}
