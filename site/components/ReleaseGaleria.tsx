'use client';

import { useEffect, useRef, useState } from 'react';
import { useReducedMotionSafe } from '@/lib/useReducedMotionSafe';
import type { Midia } from '@/lib/releases';
import { useLang } from '@/lib/i18n-client';
import { localized } from '@/lib/i18n';

const T = localized({
  pt: { item: 'Item', strip: 'Imagens e vídeos', video: 'Vídeo', image: 'Imagem', seeVideo: 'ver vídeo', seeImage: 'ver imagem' },
  en: { item: 'Item', strip: 'Images and videos', video: 'Video', image: 'Image', seeVideo: 'see video', seeImage: 'see image' },
});

// Notas da versão em destaque com a galeria: clicar num item que tem mídia
// abre ela na galeria; a legenda da mídia lembra qual item ela mostra.
export function ReleaseGaleria({ notes, media }: { notes: string[]; media: Midia[] }) {
  const t = T[useLang()];
  const [atual, setAtual] = useState(0);
  const galeria = useRef<HTMLDivElement>(null);
  const m = media[atual];
  const doItem = (i: number) => media.findIndex((x) => x.item === i + 1);

  function abrirItem(i: number) {
    const idx = doItem(i);
    if (idx < 0) return;
    setAtual(idx);
    const g = galeria.current;
    if (g && g.getBoundingClientRect().top < 0) g.scrollIntoView({ behavior: 'smooth', block: 'start' });
  }

  return (
    <>
      {m && (
        <div ref={galeria} className="mt-6 scroll-mt-24">
          <figure>
            <MidiaGrande key={m.src} midia={m} />
            {(m.legenda || m.item) && (
              <figcaption className="mt-3 text-small text-muted">
                {m.legenda}
                {m.item && notes[m.item - 1] && (
                  <span className="block text-caption">{t.item} {m.item}: {notes[m.item - 1]}</span>
                )}
              </figcaption>
            )}
          </figure>
          {media.length > 1 && (
            <ul aria-label={t.strip} className="mt-4 flex gap-2 overflow-x-auto pb-1">
              {media.map((x, i) => (
                <li key={x.src} className="shrink-0">
                  <button type="button" onClick={() => setAtual(i)} aria-current={i === atual ? 'true' : undefined}
                    aria-label={x.legenda || `${x.kind === 'video' ? t.video : t.image} ${i + 1}`}
                    className={`relative block h-14 w-24 overflow-hidden rounded-key border-2 ${i === atual ? 'border-accent' : 'border-transparent opacity-70 hover:opacity-100'}`}>
                    {/* Vídeo na faixa é só um quadrado com ícone: não baixa nada até ser aberto. */}
                    {x.kind === 'video' ? (
                      <span aria-hidden className="grid h-full w-full place-items-center bg-surface text-small text-fg">▶</span>
                    ) : (
                      // eslint-disable-next-line @next/next/no-img-element
                      <img src={x.src} alt="" loading="lazy" className="h-full w-full bg-surface object-cover" />
                    )}
                  </button>
                </li>
              ))}
            </ul>
          )}
        </div>
      )}

      <ul className="mt-6 list-disc space-y-1.5 pl-5 marker:text-muted">
        {notes.map((n, i) => {
          const idx = doItem(i);
          return (
            <li key={i}>
              {n}
              {idx >= 0 && (
                <button type="button" onClick={() => abrirItem(i)}
                  className={`ml-2 align-baseline text-small underline ${idx === atual ? 'text-accent' : 'text-muted hover:text-fg'}`}>
                  {media[idx].kind === 'video' ? t.seeVideo : t.seeImage}
                </button>
              )}
            </li>
          );
        })}
      </ul>
    </>
  );
}

// Vídeo toca sozinho, sem som e em loop; com movimento reduzido fica parado com controles.
function MidiaGrande({ midia }: { midia: Midia }) {
  const reduced = useReducedMotionSafe();
  const ref = useRef<HTMLVideoElement>(null);

  useEffect(() => {
    const v = ref.current;
    if (!v) return;
    if (reduced) v.pause();
    else v.play().catch(() => {});
  }, [reduced]);

  const classe = 'aspect-video w-full rounded-island bg-surface object-contain';
  if (midia.kind === 'video') {
    return (
      <video ref={ref} src={midia.src} className={classe} aria-label={midia.legenda || undefined}
        autoPlay={!reduced} loop muted playsInline controls={reduced} preload="metadata" />
    );
  }
  // eslint-disable-next-line @next/next/no-img-element
  return <img src={midia.src} alt={midia.legenda} className={classe} />;
}
