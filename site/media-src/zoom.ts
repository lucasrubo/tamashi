import type { TakeId } from '../lib/media';

// start > 1 começa já aproximado (push-in contínuo) e mantém o centro fixo em (cx, cy).
export type Zoom = { to: number; cx: number; cy: number; from: number; until: number; start?: number };
// from/until (segundos do corte): só borra nesse trecho, ex.: depois que a ilha abre.
export type Blur = { x: number; y: number; w: number; h: number; from?: number; until?: number };
// src: bruto de outro take (ex.: som sai do midia.mkv). poster: segundo do corte usado na capa.
export type Take = { id: TakeId; trim: [number, number]; zoom?: Zoom; blur?: Blur[]; src?: TakeId; poster?: number };

const FPS = 30;

// Cada região é copiada, borrada e colada de volta; rótulos únicos porque o ffmpeg recusa repetidos.
// O raio cabe na caixa: o boxblur recusa raio maior que metade do lado (no croma, um quarto).
function blurChain(blur: Blur[] = []): string {
  return blur
    .map((b, i) => {
      const r = Math.max(1, Math.min(20, Math.floor(Math.min(b.w, b.h) / 4) - 1));
      const when = b.from != null || b.until != null ? `:enable='between(t,${b.from ?? 0},${b.until ?? 1e6})'` : '';
      return `split[a${i}][b${i}];[b${i}]crop=${b.w}:${b.h}:${b.x}:${b.y},boxblur=${r}:2[bl${i}];[a${i}][bl${i}]overlay=${b.x}:${b.y}${when}`;
    })
    .join(',');
}

export function buildFilter(take: Take, src: { w: number; h: number }, outW: number): string {
  const outH = Math.round((outW * src.h) / src.w / 2) * 2;
  const parts: string[] = [];
  const blur = blurChain(take.blur);
  if (blur) parts.push(blur);
  parts.push(`fps=${FPS}`);

  if (!take.zoom) {
    parts.push(`scale=${outW}:-2:flags=lanczos`);
    return parts.join(',');
  }

  const z = take.zoom;
  const f0 = Math.round(z.from * FPS);
  const len = Math.max(1, Math.round((z.until - z.from) * FPS));
  const z0 = z.start ?? 1;
  const c0 = (c: number) => (z0 > 1 ? c : 0.5);
  const p = `clip((on-${f0})/${len},0,1)`;
  const e = `(${p}*${p}*(3-2*${p}))`;
  const zoom = `${z0}+(${z.to}-${z0})*${e}`;
  const cx = `(${c0(z.cx)}+(${z.cx}-${c0(z.cx)})*${e})`;
  const cy = `(${c0(z.cy)}+(${z.cy}-${c0(z.cy)})*${e})`;
  // Escala 2x antes do zoompan: sem isso o zoom treme (arredondamento em pixels inteiros).
  parts.push(`scale=${src.w * 2}:-2`);
  parts.push(
    `zoompan=z='${zoom}':x='max(0,min(iw-iw/zoom,${cx}*iw-iw/zoom/2))':y='max(0,min(ih-ih/zoom,${cy}*ih-ih/zoom/2))':d=1:s=${outW}x${outH}:fps=${FPS}`,
  );
  return parts.join(',');
}

export function ffmpegArgs(take: Take, src: { w: number; h: number }, input: string, outBase: string): string[][] {
  const [start, end] = take.trim;
  const common = ['-y', '-ss', String(start), '-t', String(+(end - start).toFixed(3)), '-i', input, '-an'];
  const vf = ['-vf', buildFilter(take, src, 1600)];
  return [
    [...common, ...vf, '-c:v', 'libvpx-vp9', '-b:v', '0', '-crf', '38', '-row-mt', '1', '-deadline', 'good', `${outBase}.webm`],
    [...common, ...vf, '-c:v', 'libx264', '-crf', '26', '-preset', 'slow', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', `${outBase}.mp4`],
    ['-y', '-i', `${outBase}.mp4`, '-vf', `select='eq(n,${Math.round((take.poster ?? 1.5) * FPS)})'`, '-frames:v', '1', '-q:v', '3', `${outBase}.jpg`],
  ];
}
