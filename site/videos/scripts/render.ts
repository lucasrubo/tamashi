// Cópia de .claude/skills/product-film/scripts/render.ts para este filme: WebGL ligado (a Tama),
// o ffmpeg completo do sistema (tem tmix) e sem áudio (o filme é mudo). Também gera os
// arquivos do hero do site (30 fps; 1600x900 por padrão, como os outros vídeos de site/public/media).
//
//   bun scripts/render.ts Hero hero --duration 34 --poster 32.7
//   bun scripts/render.ts HeroVertical hero-vertical --duration 34 --poster 32.7 --site 864x1080
//   Em inglês (o site em /en): HeroEn hero-en e HeroVerticalEn hero-vertical-en, com as mesmas opções.
import { execFileSync } from 'node:child_process';
import { mkdirSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { join, resolve } from 'node:path';

const args = process.argv.slice(2);
const flag = (name: string) => {
  const index = args.indexOf(name);
  return index === -1 ? undefined : args[index + 1];
};
const [composition, name] = args;
const duration = Number(flag('--duration'));
const posterSeconds = Number(flag('--poster') ?? duration / 2);
// Tamanho dos arquivos do site; o padrão é o dos outros vídeos de site/public/media.
const [siteW, siteH] = (flag('--site') ?? '1600x900').split('x').map(Number);
if (!composition || !name || !duration) throw new Error('Uso: bun scripts/render.ts <Composição> <nome> --duration <s> [--poster <s>]');

const root = resolve(import.meta.dirname, '..');
const out = join(root, 'out', name);
mkdirSync(out, { recursive: true });
const run = (command: string, list: string[]) => execFileSync(command, list, { cwd: root, stdio: 'inherit', shell: command === 'npx' });
const ffmpeg = 'ffmpeg';

const master = join(out, 'master-240.mp4');
const blurred = join(out, 'blurred-60.mov');

// 1. O master a 240 fps (4 subquadros por quadro de 60 fps), 4:4:4, sem áudio.
//    As props vão num arquivo: no Windows o npx passa pelo cmd, que estraga as aspas do JSON.
const props = join(out, 'props-240.json');
writeFileSync(props, JSON.stringify({ fps: 240 }));
run('npx', ['remotion', 'render', 'src/index.ts', composition, master, '--props', props,'--codec', 'h264', '--crf', '8', '--pixel-format', 'yuv444p', '--image-format', 'png', '--muted', '--gl', 'angle', '--concurrency', '8', '--log', 'error']);

// 2. Desfoque de movimento: média de cada grupo de 4 subquadros, um por grupo -> 60 fps.
//    O master sai em faixa LIMITADA, BT.601, sem marcação; ler como faixa cheia clareia os pretos.
run(ffmpeg, [
  '-v', 'error', '-y', '-i', master,
  '-vf', "tmix=frames=4:weights='1 1 1 1',select='not(mod(n+1\\,4))',setpts=N/(60*TB),scale=in_range=tv:out_range=tv:in_color_matrix=bt601:out_color_matrix=bt709,format=yuv444p10le",
  '-r', '60', '-c:v', 'prores_ks', '-profile:v', '4444', '-color_primaries', 'bt709', '-color_trc', 'bt709', '-colorspace', 'bt709', '-color_range', 'tv',
  blurred,
]);

const tag = ['-color_primaries', 'bt709', '-color_trc', 'bt709', '-colorspace', 'bt709', '-color_range', 'tv'];

// 3. O master de entrega (60 fps, no tamanho da composição) e a capa.
run(ffmpeg, ['-v', 'error', '-y', '-i', blurred, '-c:v', 'libx264', '-preset', 'slow', '-crf', '18', '-pix_fmt', 'yuv420p', ...tag, '-movflags', '+faststart', '-an', join(out, `${name}-master.mp4`)]);
run(ffmpeg, ['-v', 'error', '-y', '-ss', String(posterSeconds), '-i', blurred, '-frames:v', '1', '-q:v', '2', join(out, 'poster.jpg')]);

// 4. Para o site: 30 fps, os mesmos codecs e qualidades de media-src/zoom.ts.
const site = ['-vf', `fps=30,scale=${siteW}:${siteH}:flags=lanczos`];
run(ffmpeg, ['-v', 'error', '-y', '-i', blurred, ...site, '-c:v', 'libvpx-vp9', '-b:v', '0', '-crf', '38', '-row-mt', '1', '-deadline', 'good', '-pix_fmt', 'yuv420p', '-an', join(out, `${name}.webm`)]);
run(ffmpeg, ['-v', 'error', '-y', '-i', blurred, ...site, '-c:v', 'libx264', '-crf', '26', '-preset', 'slow', '-pix_fmt', 'yuv420p', ...tag, '-movflags', '+faststart', '-an', join(out, `${name}.mp4`)]);
run(ffmpeg, ['-v', 'error', '-y', '-ss', String(posterSeconds), '-i', blurred, '-frames:v', '1', '-vf', `scale=${siteW}:${siteH}:flags=lanczos`, '-q:v', '3', join(out, `${name}.jpg`)]);

rmSync(master);
rmSync(blurred);
rmSync(props);
for (const file of [`${name}-master.mp4`, `${name}.webm`, `${name}.mp4`, `${name}.jpg`, 'poster.jpg']) {
  console.log(`${file}: ${(statSync(join(out, file)).size / 1e6).toFixed(2)} MB`);
}
