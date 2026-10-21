import { loadFont } from '@remotion/google-fonts/Geist';
import { THEMES, SPRING } from '@/lib/tokens';
import { ACCENT_PICKS, CUES } from './cues';

// Cores medidas nos prints do app (videos/ref, 2026-10-21); ver BRAND.md.
export const C = {
  page: '#0e0e12',
  wall: '#121218',
  frame: '#0e0e12', // medido: no app a faixa da moldura tem a cor da ilha, e as duas se fundem
  island: '#0e0e12',
  fg: '#ececf1',
  muted: '#8e8e9c',
  card: '#16161c',
  line: '#26262f',
  field: '#1b1b1f',
  selected: '#2e2f34',
  track: '#27272c',
  claude: '#d97757',
  done: '#3fb950',
  accent: THEMES.branco,
} as const;

export const ACCENTS = [THEMES.branco, THEMES.vermelho, THEMES.azul, THEMES.roxo, THEMES.verde] as const;

/** Qual cor de destaque está escolhida em `t`: branco até a cena dos temas, depois a última clicada. */
export function accentIndex(t: number) {
  let i = 0;
  CUES.accentPicks.forEach((at, k) => { if (t >= at) i = ACCENT_PICKS[k]; });
  return i;
}
export const accentAt = (t: number) => ACCENTS[accentIndex(t)];

export const FONT = loadFont('normal', { weights: ['400', '500', '600'], subsets: ['latin'] }).fontFamily;

// A mola da ilha (lib/tokens.ts) sem o "type" do motion.
export const ISLAND_SPRING = { stiffness: SPRING.stiffness, damping: SPRING.damping, mass: SPRING.mass };
// A escala da ilha no quadro mudou para layout.ts: cada formato tem a sua.
