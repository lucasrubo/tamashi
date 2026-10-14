'use client';
import { useEffect, useRef, useState, type ReactNode } from 'react';
import { useReducedMotionSafe } from '@/lib/useReducedMotionSafe';
import { mediaFor, type TakeId } from '@/lib/media';

export function DemoVideo({ take, fallback, priority = false }: { take: TakeId; fallback: ReactNode; priority?: boolean }) {
  const media = mediaFor(take);
  const reduced = useReducedMotionSafe();
  const ref = useRef<HTMLVideoElement>(null);
  const [visible, setVisible] = useState(priority);

  useEffect(() => {
    if (priority || !ref.current) return;
    const io = new IntersectionObserver(([e]) => e.isIntersecting && setVisible(true), { rootMargin: '200px' });
    io.observe(ref.current);
    return () => io.disconnect();
  }, [priority]);

  useEffect(() => {
    if (!reduced || !ref.current) return;
    ref.current.pause();
    ref.current.currentTime = 0;
  }, [reduced]);

  if (!media) return <>{fallback}</>;

  return (
    <video
      ref={ref}
      className="aspect-video w-full rounded-[22px] border border-line object-cover shadow-2xl shadow-black/60"
      poster={media.poster}
      aria-label={media.alt}
      autoPlay={visible && !reduced} loop={!reduced} controls={reduced} muted playsInline
      preload={priority ? 'auto' : 'none'}
    >
      {visible && <source src={media.webm} type="video/webm" />}
      {visible && <source src={media.mp4} type="video/mp4" />}
    </video>
  );
}
