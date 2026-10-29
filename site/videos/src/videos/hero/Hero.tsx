import { AbsoluteFill, interpolateColors } from 'remotion';
import { ASSEMBLY_END } from '@/lib/soul/constants';
import { move, swapIn, type Rect } from '../../kit/move';
import { Punchlines, type Card } from '../../kit/punchlines';
import { cursorAt, type CursorKey } from '../../kit/cursor';
import { clamp01, progress, useTime } from '../../kit/time';
import { Tama, type Moods } from '../../tama/Tama';
import { CUES } from './cues';
import { ClaudeGlyph } from './icons';
import { bellAt, Island, permitirAt } from './Island';
import { accentDot, draggedAt, frameAt, PANEL_SIZES, tileCenter, volumeKnob } from './Panels';
import { EdgeWidget, SendMenu, targetCell } from './Widget';
import { accentAt, C, FONT } from './theme';
import { bandOf, LANDSCAPE, LayoutContext, PORTRAIT, type Layout } from './layout';
import { Speech } from './Speech';
import { Wallpaper } from './Wallpaper';
import { COPY, CopyContext, type Copy, type Lang } from './copy';

// A Tama pensa (roxo) enquanto o Claude trabalha e fica azul com o destaque escolhido nos temas.
const MOODS: Moods = [[0, 'calm'], [CUES.claudeLive, 'thinking'], [CUES.claudeDone, 'calm'], [CUES.accentPicks[2], 'happy']];

// A Tama fica no filme todo: forma-se no centro, fica ao lado das frases e, nas cenas,
// vai para o lugar de guia (layout.ts) e explica no balão o que a ilha mostra.
const TAMA_BOX = { w: 300, h: 590 }; // o canvas tem sempre este tamanho; o lugar só escala
const spotsOf = ({ tama }: Layout): readonly (readonly [number, Rect])[] => [
  [0, tama.center],
  [CUES.line1[0] - 0.3, tama.side],
  [CUES.line1Out + 0.05, tama.guide],
  [CUES.line2[0] - 0.3, tama.side],
  [CUES.line2Out + 0.05, tama.guide],
  [CUES.tamaRise, tama.side],
];

// O brilho da fala acompanha a cor da Tama: branca, roxa enquanto o Claude trabalha, azul no fim.
const GLOWS: readonly (readonly [number, string])[] = [
  // rgba com vírgulas: o interpolateColors do Remotion não lê a sintaxe "rgb(r g b / a)".
  [0, 'rgba(214, 222, 255, 0.55)'],
  [CUES.claudeLive, 'rgba(170, 120, 255, 0.6)'],
  [CUES.claudeDone + 0.6, 'rgba(214, 222, 255, 0.55)'],
  [CUES.accentPicks[2], 'rgba(110, 190, 255, 0.6)'],
];
function glowAt(t: number) {
  let i = 0;
  while (i + 1 < GLOWS.length && GLOWS[i + 1][0] <= t) i++;
  if (i === 0) return GLOWS[0][1];
  return interpolateColors(progress(t, GLOWS[i][0], 0.8), [0, 1], [GLOWS[i - 1][1], GLOWS[i][1]]);
}

function tamaRect(t: number, L: Layout): Rect {
  const spots = spotsOf(L);
  let i = 0;
  while (i + 1 < spots.length && spots[i + 1][0] <= t) i++;
  return i === 0 ? spots[0][1] : move(t, spots[i][0], spots[i - 1][1], spots[i][1]);
}

function tamaOpacity(t: number) {
  return progress(t, 0, CUES.tamaWake + 0.1) * (1 - progress(t, CUES.tamaGone - 0.15, 0.15));
}

// O relógio do fogo: as partículas voam e se juntam em ~1,6 s, depois a alma queima;
// no fim o relógio volta a zero e as partículas voam de volta para fora.
function fireAt(t: number) {
  const formed = CUES.tamaFormed - CUES.tamaWake;
  if (t < CUES.tamaFormed) return ASSEMBLY_END * clamp01((t - CUES.tamaWake) / formed) ** 0.7;
  if (t >= CUES.tamaDissolve) return ASSEMBLY_END * (1 - progress(t, CUES.tamaDissolve, CUES.tamaGone - CUES.tamaDissolve));
  return ASSEMBLY_END + (t - CUES.tamaFormed);
}

// O fundo baixa atrás das frases e da Tama, para o texto ler por cima do brilho.
// A última fica baixa até o fim, como no quadro 0.
function wallOpacity(t: number) {
  const dim = (from: number, to: number) => progress(t, from - 0.3, 0.3) * (1 - progress(t, to, 0.3));
  return 1 - 0.75 * Math.max(dim(0, CUES.line1Out), dim(CUES.line2[0], CUES.line2Out), dim(CUES.line3[0], Infinity));
}

// Cada linha pega os tempos dela na ordem; a segunda continua de onde a primeira parou.
const words = ({ words: list, accent = [] }: { words: string[]; accent?: string[] }, at: readonly number[]) => list.map((text, i) => ({ text, at: at[i], accent: accent.includes(text) }));
const twoLines = (lines: Copy['line1'], at: readonly number[]) => [words(lines[0], at), words(lines[1], at.slice(lines[0].words.length))];

// O logo ocupa a caixa de 0,82em das frases (kit/punchlines): com tamanho fixo, no celular
// a letra menor deixava a caixa estreita e o logo passava por cima do "C".
const cardsOf = ({ punch }: Layout, copy: Copy): Card[] => {
  const { before, name, after, line2 } = copy.claude;
  // O tempo 0 é o do nome; o artigo (só em pt) entra junto com ele.
  const claude = [...(before ? [{ text: before, at: CUES.line2[0] }] : []), { text: name, at: CUES.line2[0], logo: <ClaudeGlyph size="100%" /> }, { text: after, at: CUES.line2[1] }];
  return [
    { lines: twoLines(copy.line1, CUES.line1), out: CUES.line1Out, y: punch.y, size: punch.size },
    { lines: [claude, words(line2, CUES.line2.slice(2))], out: CUES.line2Out, y: punch.y, size: punch.size },
    { lines: twoLines(copy.line3, CUES.line3), out: CUES.line3Out, y: punch.y, size: punch.finalSize },
  ];
};
const CARDS = Object.fromEntries((['pt', 'en'] as const).map((lang) => [lang, { landscape: cardsOf(LANDSCAPE, COPY[lang]), portrait: cardsOf(PORTRAIT, COPY[lang]) }])) as Record<Lang, Record<Format, Card[]>>;

function WinKey({ t, at }: { t: number; at: { x: number; y: number } }) {
  const s = swapIn(t, CUES.winKey - 0.18, CUES.searchOpen + 0.3);
  if (!s.visible) return null;
  const down = progress(t, CUES.winPress, 0.08) * (1 - progress(t, CUES.winPress + 0.2, 0.12));
  return (
    // Entre a ilha e a fala da Tama, sem cobrir nenhuma das duas.
    <div style={{ position: 'absolute', left: at.x, top: at.y, width: 140, height: 140, opacity: s.opacity, filter: s.filter }}>
      <div style={{ position: 'absolute', inset: 0, borderRadius: 22, background: C.card, border: `2px solid ${C.line}`, boxShadow: `0 ${6 * (1 - down)}px 0 0 ${C.line}`, translate: `0 ${6 * down}px`, display: 'grid', placeItems: 'center' }}>
        <svg width="54" height="54" viewBox="0 0 20 20">{[[1, 1], [11, 1], [1, 11], [11, 11]].map(([x, y]) => <rect key={`${x}-${y}`} x={x} y={y} width="8" height="8" rx="1" fill={C.fg} />)}</svg>
      </div>
    </div>
  );
}

function WinCursor({ x, y, squash }: { x: number; y: number; squash: number }) {
  return (
    <svg width={38} height={38} viewBox="0 0 24 24" style={{ position: 'absolute', left: x - 5, top: y - 2, scale: String(squash), transformOrigin: '5px 2px', overflow: 'visible' }}>
      <path d="M4 2v17.5l4.4-4.2 3 6.7 2.9-1.3-3-6.6h6.2Z" fill="#ffffff" stroke="#000000" strokeWidth={1.1} strokeLinejoin="round" />
    </svg>
  );
}

// Pontos das abas no quadro: a ilha aberta naquela aba, centrada no quadro.
type P = { x: number; y: number };
const inTab = (L: Layout, tab: keyof typeof PANEL_SIZES) => (p: P) => frameAt(L.W / 2, bandOf(L), L.zoom, PANEL_SIZES[tab][0], p.x, p.y);

function cursorKeys(L: Layout): CursorKey[] {
  const cx = L.W / 2, R = L.rest;
  const inApps = inTab(L, 'apps'), inControls = inTab(L, 'controls'), inConfig = inTab(L, 'config');
  const perm = permitirAt(cx, L.zoom);
  const bell = bellAt(cx, L.zoom);
  const cell = targetCell(bell, L);
  const grab = inApps(draggedAt(CUES.appsGrab));
  const drop = inApps(draggedAt(CUES.appsDrop));
  const bt = inControls(tileCenter(1));
  const knob0 = inControls(volumeKnob(CUES.sliderGrab));
  const knob1 = inControls(volumeKnob(CUES.sliderDrop));
  const dots = CUES.accentPicks.map((at, k) => ({ at, ...inConfig(accentDot([1, 3, 2][k])) }));
  return [
    { t: 0, ...R.apps },
    { t: CUES.searchClose, ...R.apps },
    { t: CUES.appsGrab, x: grab.x, y: grab.y, click: true, release: CUES.appsDrop },
    { t: CUES.appsDrop, x: drop.x, y: drop.y },
    { t: CUES.tileClick, x: bt.x + 22, y: bt.y + 6, click: true },
    { t: CUES.sliderGrab, x: knob0.x, y: knob0.y, click: true, release: CUES.sliderDrop },
    { t: CUES.sliderDrop, x: knob1.x, y: knob1.y },
    { t: CUES.controlsClose + 0.4, ...R.afterControls },
    { t: CUES.permOpen + 0.3, ...R.perm },
    // À direita da palavra, nunca por cima do texto.
    { t: CUES.permClick, x: perm.x + 72, y: perm.y + 4, click: true },
    { t: CUES.themeOpen + 0.3, ...R.theme },
    // Uma cor de destaque por tempo.
    ...dots.map((d) => ({ t: d.at, x: d.x, y: d.y, click: true })),
    { t: CUES.notifOpen + 0.3, ...R.notif },
    // Clique direito no sino, depois o canto de baixo à direita na mini tela.
    { t: CUES.menuOpen, x: bell.x, y: bell.y, click: true },
    { t: CUES.menuHover, x: cell.x, y: cell.y },
    { t: CUES.sendClick, x: cell.x, y: cell.y, click: true },
    { t: CUES.widgetClose - 0.4, ...R.afterWidget },
  ];
}
const KEYS = { landscape: cursorKeys(LANDSCAPE), portrait: cursorKeys(PORTRAIT) };

function cursorFor(t: number, L: Layout, keys: CursorKey[]) {
  const c = cursorAt(t, keys, (x, y) => ({ x, y }));
  // Segurando, o cursor vai junto com o que arrasta.
  if (t > CUES.appsGrab && t < CUES.appsDrop) return { ...c, ...inTab(L, 'apps')(draggedAt(t)) };
  if (t > CUES.sliderGrab && t < CUES.sliderDrop) return { ...c, ...inTab(L, 'controls')(volumeKnob(t)) };
  return c;
}

const cursorShown = (t: number) => (t > CUES.searchClose - 0.1 && t < CUES.controlsClose + 0.4) || (t > CUES.permOpen && t < CUES.widgetClose);

export type Format = 'landscape' | 'portrait';

/** O filme do hero; `format` escolhe o layout (16:9 para o computador, 4:5 para o celular) e `lang` a língua. */
export function Hero({ format = 'landscape', lang = 'pt' }: { format?: Format; lang?: Lang }) {
  const L = format === 'portrait' ? PORTRAIT : LANDSCAPE;
  const t = useTime();
  const { W, H } = L;
  const cx = W / 2, band = bandOf(L);
  const tama = tamaRect(t, L);
  const tamaAlpha = tamaOpacity(t);
  const cursor = cursorFor(t, L, KEYS[format]);
  const besideTama = t < CUES.line1Out + 0.3 || (t >= CUES.line2[0] - 0.3 && t < CUES.line2Out + 0.3) || t >= CUES.tamaRise;

  return (
    <LayoutContext.Provider value={L}>
    <CopyContext.Provider value={COPY[lang]}>
      <AbsoluteFill style={{ background: C.frame, fontFamily: FONT }}>
        {/* A tela: o papel de parede do filme dentro da moldura do Tamashi. */}
        <div style={{ position: 'absolute', left: band, right: band, top: band, bottom: band, borderRadius: 25 * L.zoom, overflow: 'hidden', background: C.wall }}>
          <div style={{ position: 'absolute', left: -band, top: -band, width: W, height: H, opacity: wallOpacity(t) }}><Wallpaper t={t} /></div>
        </div>
        <EdgeWidget t={t} cx={cx} W={W} H={H} band={band} />
        <Island t={t} cx={cx} />
        <SendMenu t={t} click={bellAt(cx, L.zoom)} />
        {tamaAlpha > 0 ? (
          <div style={{ position: 'absolute', left: tama.x, top: tama.y, opacity: tamaAlpha, scale: String(tama.h / TAMA_BOX.h), transformOrigin: '0 0' }}>
            <Tama t={t} fire={fireAt(t)} moods={MOODS} w={TAMA_BOX.w} h={TAMA_BOX.h} dpr={1.2} />
          </div>
        ) : null}
        <Speech t={t} x={L.speech.x} y={L.speech.y} size={L.speech.size} maxWidth={L.speech.maxWidth} from={{ x: tama.x + tama.w * 0.55, y: tama.y + tama.h * 0.5 }} glow={glowAt(t)} />
        <WinKey t={t} at={L.winKey} />
        <div style={{ position: 'absolute', inset: 0, left: besideTama ? L.punch.besideX : 0 }}>
          <Punchlines t={t} cards={CARDS[lang][format]} theme={{ font: FONT, color: C.fg, accent: accentAt(t) }} />
        </div>
        {cursorShown(t) ? <WinCursor x={cursor.x} y={cursor.y} squash={cursor.squash} /> : null}
      </AbsoluteFill>
    </CopyContext.Provider>
    </LayoutContext.Provider>
  );
}
