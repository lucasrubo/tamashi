// Uso (em site/): npx tsx media-src/edit.ts [takeId...]
import { spawnSync } from 'node:child_process';
import { readFileSync, existsSync, statSync, mkdirSync } from 'node:fs';
import path from 'node:path';
import { ffmpegArgs, type Take } from './zoom';

const root = path.resolve(__dirname, '..');
const takes: Take[] = JSON.parse(readFileSync(path.join(__dirname, 'takes.json'), 'utf8'));
const only = process.argv.slice(2);
mkdirSync(path.join(root, 'public/media'), { recursive: true });

function probe(file: string) {
  const r = spawnSync('ffprobe', ['-v', 'error', '-select_streams', 'v:0', '-show_entries', 'stream=width,height', '-of', 'csv=p=0', file], { encoding: 'utf8' });
  const [w, h] = r.stdout.trim().split(',').map(Number);
  return { w, h };
}

for (const take of takes.filter((t) => !only.length || only.includes(t.id))) {
  const input = path.join(__dirname, 'raw', `${take.src ?? take.id}.mkv`);
  if (!existsSync(input)) { console.warn(`pulando ${take.id}: sem ${input}`); continue; }
  const outBase = path.join(root, 'public/media', take.id);
  for (const args of ffmpegArgs(take, probe(input), input, outBase)) {
    const r = spawnSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', ...args], { stdio: 'inherit' });
    if (r.status !== 0) throw new Error(`ffmpeg falhou em ${take.id}`);
  }
  const mb = (ext: string) => (statSync(`${outBase}.${ext}`).size / 1048576).toFixed(2);
  console.log(`${take.id}: webm ${mb('webm')} MB · mp4 ${mb('mp4')} MB`);
}
