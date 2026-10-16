import { describe, it, expect } from 'vitest';
import { buildFilter, ffmpegArgs, type Take } from './zoom';

const src = { w: 2560, h: 1440 };

describe('buildFilter', () => {
  it('sem zoom: só escala para a largura de saída a 30 fps', () => {
    expect(buildFilter({ id: 'atalho-alt', trim: [0, 4] }, src, 1600)).toBe('fps=30,scale=1600:-2:flags=lanczos');
  });

  it('zoom: zoompan com easing entre from e until, no tamanho de saída', () => {
    const t: Take = { id: 'hero', trim: [1, 7], zoom: { to: 2.5, cx: 0.5, cy: 0.04, from: 1, until: 2.5 } };
    const f = buildFilter(t, src, 1600);
    expect(f).toMatch(/^fps=30,scale=5120:-2,zoompan=/);
    expect(f).toContain("s=1600x900");
    expect(f).toContain('d=1');
    // smoothstep de 30 a 75 quadros (1 s e 2,5 s a 30 fps)
    expect(f).toContain('clip((on-30)/45,0,1)');
  });

  it('start > 1: push-in contínuo do nível inicial, com centro fixo', () => {
    const t: Take = { id: 'apps', trim: [0, 6], zoom: { start: 2.6, to: 3.2, cx: 0.5, cy: 0.06, from: 0, until: 6 } };
    const f = buildFilter(t, src, 1600);
    expect(f).toContain("z='2.6+(3.2-2.6)*");
    expect(f).toContain('(0.06+(0.06-0.06)*');
  });

  it('from == until não divide por zero', () => {
    const t: Take = { id: 'atalho-alt', trim: [0, 4], zoom: { to: 2, cx: 0.5, cy: 0.5, from: 1, until: 1 } };
    expect(buildFilter(t, src, 1600)).toContain('clip((on-30)/1,0,1)');
  });

  it('blur vem antes do zoom, nas coordenadas da fonte', () => {
    const t: Take = { id: 'controles', trim: [0, 7], blur: [{ x: 100, y: 200, w: 300, h: 40 }] };
    const f = buildFilter(t, src, 1600);
    expect(f.indexOf('boxblur')).toBeLessThan(f.indexOf('scale=1600'));
    expect(f).toContain('crop=300:40:100:200');
    expect(f).toContain('overlay=100:200');
  });
});

describe('blur com intervalo', () => {
  it('from/until liga o overlay só nesse trecho', () => {
    const t: Take = { id: 'atalho-alt', trim: [0, 8], blur: [{ x: 0, y: 0, w: 100, h: 100, from: 3 }] };
    expect(buildFilter(t, src, 1600)).toContain("overlay=0:0:enable='between(t,3,1000000)'");
  });
});

describe('ffmpegArgs', () => {
  it('gera webm, mp4 e poster, sem áudio', () => {
    const [webm, mp4, poster] = ffmpegArgs({ id: 'atalho-alt', trim: [0.5, 4.5] }, src, 'raw/alt.mkv', 'public/media/alt');
    expect(webm).toEqual(expect.arrayContaining(['-ss', '0.5', '-t', '4', '-an', '-c:v', 'libvpx-vp9', 'public/media/alt.webm']));
    expect(mp4).toEqual(expect.arrayContaining(['-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', 'public/media/alt.mp4']));
    expect(poster).toEqual(expect.arrayContaining(["select='eq(n,45)'", '-frames:v', '1', 'public/media/alt.jpg']));
  });

  it('poster escolhe o quadro da capa em segundos do corte', () => {
    const [, , poster] = ffmpegArgs({ id: 'atalho-alt', trim: [0, 8], poster: 4 }, src, 'raw/alt.mkv', 'public/media/alt');
    expect(poster).toContain("select='eq(n,120)'");
  });
});
