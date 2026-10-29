import type { ReactNode } from 'react';
import { step, track } from '../../kit/spring';
import { swapIn } from '../../kit/move';
import { clamp01, progress } from '../../kit/time';
import { TamaGlyph } from '../../tama/Tama';
import { CUES } from './cues';
import { AppCalc, AppFolder, AppSnip, ClaudeGlyph, IconWeb } from './icons';
import { Apps, Config, Controls, PANEL_SIZES } from './Panels';
import { C, ISLAND_SPRING } from './theme';
import { bandOf, useLayout } from './layout';
import { useCopy } from './copy';
import { Header, HEADER, text } from './ui';

// A ilha do app redesenhada dos prints de 2026-10-21 (videos/ref e os da pessoa): o IslandDemo
// do site está desatualizado e corre no relógio do motion. Medidas em px do app (1x), ampliadas pela escala do layout (layout.ts).

const SIZES = {
  none: [120, 0],
  clock: [200, 34],
  live: [300, 40],
  search: [708, 150],
  searchFull: [708, 236],
  perm: [560, 160],
  done: [230, 40],
  notif: [600, 186],
  ...PANEL_SIZES,
} as const;

type Size = keyof typeof SIZES;

// Tamanho no tempo: a ilha muda de alvo e a mola da ilha (lib/tokens.ts) faz o resto.
const SCRIPT: readonly (readonly [number, Size])[] = [
  [0, 'none'],
  [CUES.pillIn, 'clock'],
  [CUES.searchOpen, 'search'],
  [CUES.results[0], 'searchFull'],
  [CUES.searchClose, 'apps'],
  [CUES.controlsOpen, 'controls'],
  [CUES.controlsClose, 'clock'],
  [CUES.claudeLive, 'live'],
  [CUES.permOpen, 'perm'],
  [CUES.claudeDone, 'done'],
  [CUES.themeOpen, 'config'],
  // Config passa direto para Notificações (themeClose === notifOpen): as chaves precisam vir em ordem.
  [CUES.notifOpen, 'notif'],
  [CUES.sendClick, 'clock'],
  [CUES.islandOut, 'none'],
];


export function islandSize(t: number) {
  const keys = (i: 0 | 1) => SCRIPT.map(([at, s]) => [at, SIZES[s][i]] as const);
  return { w: track(t, keys(0), ISLAND_SPRING), h: track(t, keys(1), ISLAND_SPRING) };
}

function Layer({ t, from, to, children }: { t: number; from: number; to: number; children: ReactNode }) {
  const s = swapIn(t, from, to);
  if (!s.visible) return null;
  return <div style={{ position: 'absolute', inset: 0, opacity: s.opacity, filter: s.filter }}>{children}</div>;
}

const timer = (seconds: number) => `${Math.floor(seconds / 60)}:${String(Math.floor(seconds % 60)).padStart(2, '0')}`;

function Search({ t }: { t: number }) {
  const copy = useCopy().search;
  const typed = 'calc'.slice(0, CUES.typed.filter((at) => t >= at).length);
  const caret = Math.floor(t * 2) % 2 === 0;
  const rows = [
    { icon: <AppCalc size={20} />, title: copy.app, note: copy.appNote },
    { icon: <div style={{ width: 18, height: 18, color: C.muted }}><IconWeb /></div>, title: 'calc', note: copy.web },
  ];
  return (
    <>
      <Header tab={3} />
      <div style={{ position: 'absolute', left: 74, right: 74, top: 56, height: 42, borderRadius: 21, background: C.field, border: `1px solid ${C.selected}`, display: 'flex', alignItems: 'center', paddingLeft: 20 }}>
        <span style={text(15, typed ? C.fg : C.muted, 400)}>{typed || copy.placeholder}</span>
        {typed && caret ? <span style={{ width: 1.5, height: 18, background: C.fg, marginLeft: 1 }} /> : null}
      </div>
      {rows.map((row, i) => {
        const u = clamp01((t - CUES.results[i]) / 0.2);
        const picked = i === 0 && t >= CUES.resultPick;
        return (
          <div key={i} style={{ position: 'absolute', left: 74, right: 74, top: 108 + i * 38, height: 36, borderRadius: 10, background: i === 0 ? C.selected : 'transparent', opacity: u, translate: `0 ${(1 - u) * 8}px`, display: 'flex', alignItems: 'center', gap: 12, padding: '0 14px', scale: picked ? String(1 - 0.02 * Math.sin(Math.PI * progress(t, CUES.resultPick, 0.16))) : undefined }}>
            {row.icon}
            <span style={{ ...text(15), flex: 1 }}>{row.title}</span>
            <span style={text(12.5, C.muted, 400)}>{row.note}</span>
          </div>
        );
      })}
    </>
  );
}

function Live({ t }: { t: number }) {
  const copy = useCopy();
  return (
    <div style={{ position: 'absolute', inset: 0, display: 'flex', alignItems: 'center', padding: '0 16px', gap: 10 }}>
      <ClaudeGlyph size={15} rotate={(t * 225) % 360} />
      <span style={{ ...text(13.5, C.fg, 600), flex: 1 }}>{copy.live}</span>
      <span style={text(13.5, C.claude, 600)}>{timer(12 + t - CUES.claudeLive)}</span>
    </div>
  );
}

function Permission({ t }: { t: number }) {
  const copy = useCopy().perm;
  const pressed = t >= CUES.permClick && t < CUES.permClick + 0.16;
  const button = (label: string, primary: boolean) => (
    <div style={{ flex: primary ? 1.1 : 1, height: 40, borderRadius: 20, display: 'grid', placeItems: 'center', background: primary ? '#f4f4f6' : C.field, scale: primary && pressed ? '0.96' : undefined, ...text(13.5, primary ? '#0e0e12' : C.fg, 600) }}>{label}</div>
  );
  return (
    <div style={{ position: 'absolute', inset: 0, padding: '18px 22px', display: 'flex', flexDirection: 'column', gap: 12 }}>
      <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
        <ClaudeGlyph size={16} />
        <span style={text(14.5, C.fg, 600)}>{copy.title}</span>
        <span style={text(14.5, C.muted, 500)}>tamashi</span>
      </div>
      <div style={{ height: 44, borderRadius: 12, background: C.field, display: 'flex', alignItems: 'center', padding: '0 16px', fontFamily: 'Consolas, monospace', fontSize: 14, color: C.fg, fontWeight: 600 }}>bun run build</div>
      <div style={{ display: 'flex', gap: 8 }}>{button(copy.allow, true)}{button(copy.always, false)}{button(copy.deny, false)}</div>
    </div>
  );
}

function Done() {
  const copy = useCopy();
  return (
    <div style={{ position: 'absolute', inset: 0, display: 'flex', alignItems: 'center', padding: '0 16px', gap: 10 }}>
      <svg width="16" height="16" viewBox="0 0 16 16"><circle cx="8" cy="8" r="8" fill={C.done} /><path d="m4.6 8.2 2.2 2.2 4.6-4.8" fill="none" stroke={C.page} strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" /></svg>
      <span style={{ ...text(13.5, C.fg, 600), flex: 1 }}>{copy.done}</span>
      <span style={text(13.5, C.done, 600)}>{timer(41)}</span>
    </div>
  );
}

const Clock = () => <div style={{ position: 'absolute', inset: 0, display: 'grid', placeItems: 'center', ...text(13, C.fg, 600) }}>14:44</div>;

/** O painel de Notificações, como no print: título, "Limpar tudo" e um card. Viaja até a borda (Widget.tsx). */
export const NOTIF = { w: 468, h: 112 };
export function NotifList() {
  const copy = useCopy().notif;
  return (
    <div style={{ width: NOTIF.w, height: NOTIF.h, position: 'relative' }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', height: 24 }}>
        <span style={text(14, C.fg, 600)}>{copy.title}</span>
        <span style={text(12.5, C.muted, 500)}>{copy.clear}</span>
      </div>
      <div style={{ position: 'absolute', left: 0, right: 0, top: 34, height: 76, borderRadius: 12, background: C.card, padding: '12px 14px 0 44px' }}>
        <div style={{ position: 'absolute', left: 14, top: 13 }}><AppSnip size={20} /></div>
        <div style={{ display: 'flex', justifyContent: 'space-between' }}>
          <span style={text(12, C.muted, 500)}>{copy.app}</span>
          <span style={text(12, C.muted, 500)}>{copy.when}</span>
        </div>
        <div style={{ ...text(14, C.fg, 600), marginTop: 2 }}>{copy.text}</div>
        <div style={{ ...text(12, C.muted, 400), marginTop: 2 }}>{copy.detail}</div>
      </div>
    </div>
  );
}
const NOTIF_AT = { x: (SIZES.notif[0] - NOTIF.w) / 2, y: HEADER + 6 };

/** Onde a lista de Notificações está no quadro com a ilha aberta nela (ponto de partida da viagem). */
export const notifFrom = (cx: number, z: number) => ({ x: cx + (-SIZES.notif[0] / 2 + NOTIF_AT.x) * z, y: 14 * z + NOTIF_AT.y * z });
/** Centro do sino no quadro com a ilha em Notificações. */
export const bellAt = (cx: number, z: number) => ({ x: cx + (SIZES.notif[0] / 2 - 16 - 17) * z, y: 14 * z + (11 + 17) * z });
/** Centro do botão Permitir no quadro, pelas medidas do card (conferido com stills). */
export const permitirAt = (cx: number, z: number) => ({ x: cx + (-280 + 22 + 88) * z, y: 14 * z + 123 * z });

/**
 * As bolhas coladas na pílula (IslandWindow.qml: 24 px, 12 px da ilha, uma ao lado da outra):
 * à esquerda um item fixado; à direita o Claude e a Tama, esta com o anel vermelho e a contagem.
 */
function Bubbles({ t, w }: { t: number; w: number }) {
  const D = 24, GAP = 12, cy = 20;
  const pop = (at: number) => step(t - at, { stiffness: 260, damping: 18 });
  const bubble = (key: string, x: number, at: number, inner: ReactNode, ring?: string) => {
    // Saem no fim, para o último quadro ser igual ao primeiro.
    const s = pop(at) - pop(CUES.islandOut - 0.2);
    if (s <= 0.01) return null;
    return (
      <div key={key} style={{ position: 'absolute', left: x - D / 2, top: cy - D / 2, width: D, height: D, borderRadius: D / 2, background: C.island, display: 'grid', placeItems: 'center', scale: String(s), boxShadow: ring ? `0 0 0 1.5px ${ring}` : undefined }}>
        {inner}
      </div>
    );
  };
  const right = (n: number) => w / 2 + GAP + D / 2 + n * D + n * 4;
  return (
    <>
      {bubble('pin', -(w / 2 + GAP + D / 2), CUES.pillIn + 0.25, <AppFolder size={14} />)}
      {bubble('claude', right(0), CUES.claudeLive, <ClaudeGlyph size={12} />)}
      {bubble('tama', right(1), CUES.claudeLive + 0.12, <>
        <div style={{ width: 10, height: 18, overflow: 'hidden' }}><TamaGlyph t={t} w={10} h={18} /></div>
        <div style={{ position: 'absolute', right: -5, top: -5, minWidth: 13, height: 13, borderRadius: 7, background: '#e5484d', display: 'grid', placeItems: 'center', ...text(8.5, '#ffffff', 700) }}>1</div>
      </>, '#e5484d')}
    </>
  );
}

/** A ilha pendurada na faixa de cima da moldura, centrada em `cx` (px do quadro). */
export function Island({ t, cx }: { t: number; cx: number }) {
  const L = useLayout();
  const { w, h } = islandSize(t);
  if (h < 1) return null;
  const r = 22;
  return (
    <div style={{ position: 'absolute', left: cx, top: bandOf(L), width: w, height: h, translate: '-50% 0', scale: String(L.zoom), transformOrigin: '50% 0' }}>
      {/* Os cantos de cima viram arco para dentro da moldura, como no app. */}
      {[-1, 1].map((side) => (
        <svg key={side} width={14} height={14} viewBox="0 0 14 14" style={{ position: 'absolute', top: 0, [side < 0 ? 'left' : 'right']: -14, scale: side < 0 ? undefined : '-1 1' }}>
          <path d="M0 0H14V14A14 14 0 0 0 0 0Z" fill={C.island} />
        </svg>
      ))}
      <div style={{ position: 'absolute', left: '50%', top: 0 }}><Bubbles t={t} w={w} /></div>
      <div style={{ position: 'absolute', inset: 0, background: C.island, borderRadius: `0 0 ${r}px ${r}px`, overflow: 'hidden', boxShadow: '0 16px 40px -16px rgb(0 0 0 / 0.7)' }}>
        <Layer t={t} from={CUES.pillIn} to={CUES.searchOpen}><Clock /></Layer>
        <Layer t={t} from={CUES.searchOpen - 0.12} to={CUES.searchClose}><Search t={t} /></Layer>
        <Layer t={t} from={CUES.searchClose - 0.12} to={CUES.controlsOpen}><Apps t={t} /></Layer>
        <Layer t={t} from={CUES.controlsOpen - 0.12} to={CUES.controlsClose}><Controls t={t} /></Layer>
        <Layer t={t} from={CUES.controlsClose} to={CUES.claudeLive}><Clock /></Layer>
        <Layer t={t} from={CUES.claudeLive} to={CUES.permOpen}><Live t={t} /></Layer>
        <Layer t={t} from={CUES.permOpen} to={CUES.claudeDone}><Permission t={t} /></Layer>
        <Layer t={t} from={CUES.claudeDone} to={CUES.themeOpen}><Done /></Layer>
        <Layer t={t} from={CUES.themeOpen - 0.12} to={CUES.themeClose}><Config t={t} /></Layer>
        <Layer t={t} from={CUES.notifOpen} to={CUES.sendClick + 0.1}>
          <Header tab={-1} panel="bell" />
          {/* A lista sai daqui no clique e segue viajando (Widget.tsx). */}
          {t < CUES.sendClick ? <div style={{ position: 'absolute', left: NOTIF_AT.x, top: NOTIF_AT.y }}><NotifList /></div> : null}
        </Layer>
        <Layer t={t} from={CUES.sendClick} to={CUES.islandOut - 0.15}><Clock /></Layer>
      </div>
    </div>
  );
}
