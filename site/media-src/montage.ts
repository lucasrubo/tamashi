// Monta o hero com trechos de vários takes, cada um com zoom, ligados por transições.
// Uso (em site/): npx tsx media-src/montage.ts
import { spawnSync } from 'node:child_process';
import { readFileSync, statSync, mkdirSync } from 'node:fs';
import path from 'node:path';
import { buildFilter, type Zoom } from './zoom';
import type { TakeId } from '../lib/media';

type Segment = { src: TakeId; trim: [number, number]; zoom: Zoom };
type Montage = { out: TakeId; fade: number; transition: string; segments: Segment[] };

const root = path.resolve(__dirname, '..');
const m: Montage = JSON.parse(readFileSync(path.join(__dirname, 'montage.json'), 'utf8'));
const tmp = path.join(__dirname, 'raw', 'montage');
mkdirSync(tmp, { recursive: true });

function ffmpeg(args: string[]) {
  const r = spawnSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', ...args], { stdio: 'inherit' });
  if (r.status !== 0) throw new Error(`ffmpeg falhou: ${args.join(' ')}`);
}

function probe(file: string) {
  const r = spawnSync('ffprobe', ['-v', 'error', '-select_streams', 'v:0', '-show_entries', 'stream=width,height', '-of', 'csv=p=0', file], { encoding: 'utf8' });
  if (r.status !== 0) throw new Error(`ffprobe falhou em ${file}`);
  const [w, h] = r.stdout.trim().split(',').map(Number);
  return { w, h };
}

const parts = m.segments.map((s, i) => {
  const input = path.join(__dirname, 'raw', `${s.src}.mkv`);
  const out = path.join(tmp, `${i}.mp4`);
  const vf = buildFilter({ id: s.src, trim: s.trim, zoom: s.zoom }, probe(input), 1600);
  ffmpeg(['-ss', String(s.trim[0]), '-t', String(+(s.trim[1] - s.trim[0]).toFixed(3)), '-i', input, '-an', '-vf', vf,
    '-c:v', 'libx264', '-crf', '12', '-preset', 'fast', '-pix_fmt', 'yuv420p', out]);
  return { file: out, dur: s.trim[1] - s.trim[0] };
});

// xfade encadeado: cada transição começa fade segundos antes do fim acumulado.
let chain = '';
let acc = parts[0].dur;
let last = '[0:v]';
for (let i = 1; i < parts.length; i++) {
  const label = `[x${i}]`;
  chain += `${last}[${i}:v]xfade=transition=${m.transition}:duration=${m.fade}:offset=${(acc - m.fade).toFixed(3)}${label};`;
  acc += parts[i].dur - m.fade;
  last = label;
}
chain += `${last}format=yuv420p[v]`;

const inputs = parts.flatMap((p) => ['-i', p.file]);
const outBase = path.join(root, 'public/media', m.out);
ffmpeg([...inputs, '-filter_complex', chain, '-map', '[v]', '-an', '-c:v', 'libvpx-vp9', '-b:v', '0', '-crf', '38', '-row-mt', '1', '-deadline', 'good', `${outBase}.webm`]);
ffmpeg([...inputs, '-filter_complex', chain, '-map', '[v]', '-an', '-c:v', 'libx264', '-crf', '26', '-preset', 'slow', '-movflags', '+faststart', `${outBase}.mp4`]);
ffmpeg(['-i', `${outBase}.mp4`, '-vf', "select='eq(n,45)'", '-frames:v', '1', '-q:v', '3', `${outBase}.jpg`]);

const mb = (ext: string) => (statSync(`${outBase}.${ext}`).size / 1048576).toFixed(2);
console.log(`${m.out}: ${acc.toFixed(1)} s · webm ${mb('webm')} MB · mp4 ${mb('mp4')} MB`);
