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

  // <source> que entra depois da montagem não é lido sozinho: o vídeo precisa de load().
  useEffect(() => {
    const v = ref.current;
    if (priority || !visible || !v) return;
    v.load();
    if (!reduced) v.play().catch(() => {});
  }, [priority, visible, reduced]);

  useEffect(() => {
    if (!reduced || !ref.current) return;
    ref.current.pause();
    ref.current.currentTime = 0;
  }, [reduced]);

  if (!media) return <>{fallback}</>;

  return (
    <video
      ref={ref}
      className="aspect-video w-full rounded-island bg-surface object-cover"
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
