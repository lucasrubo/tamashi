import type { ReactNode } from 'react';
import { step } from '../../kit/spring';
import { clamp01, progress } from '../../kit/time';
import { Easing } from 'remotion';
import { CUES } from './cues';
import { AppBrowser, AppCalc, AppFolder, AppMusic, AppNotes, AppTerminal, IconBluetooth, IconPalette, IconPlane, IconSound, IconSun, IconWifi } from './icons';
import { ACCENTS, accentAt, accentIndex, C } from './theme';
import { Header, HEADER, text } from './ui';
import { useCopy } from './copy';

// As abas Apps, Controles e Config, redesenhadas dos prints e de qml/tabs (AppsTab, ControlsTab,
// config/AppearanceSettings). Medidas em px do app (1x); `frameAt` leva um ponto para o quadro.

export const PANEL_SIZES = { apps: [560, 132], controls: [560, 272], config: [640, 246] } as const;

/** Um ponto (px da ilha, 1x) no quadro, com a ilha aberta com largura `w` e centrada em `cx`. */
export const frameAt = (cx: number, top: number, zoom: number, w: number, x: number, y: number) => ({ x: cx + (x - w / 2) * zoom, y: top + y * zoom });

const ease = Easing.bezier(0.42, 0, 0.2, 1);
const lift = { stiffness: 320, damping: 22 };

// --- Apps: a fileira de fixados; o segundo vai para a quarta casa.
const APPS: { key: string; icon: (s: number) => ReactNode }[] = [
  { key: 'pasta', icon: (s) => <AppFolder size={s} /> },
  { key: 'notas', icon: (s) => <AppNotes size={s} /> },
  { key: 'navegador', icon: (s) => <AppBrowser size={s} /> },
  { key: 'terminal', icon: (s) => <AppTerminal size={s} /> },
  { key: 'calc', icon: (s) => <AppCalc size={s} /> },
  { key: 'musica', icon: (s) => <AppMusic size={s} /> },
];
const SLOT = 56, ROW_Y = HEADER + 4, BOX = 46;
const slotX = (i: number) => (PANEL_SIZES.apps[0] - (APPS.length - 1) * SLOT - BOX) / 2 + i * SLOT;
const FROM = 1, TO = 3;

/** Onde o app arrastado está (centro, px da ilha) em `t`. */
export function draggedAt(t: number) {
  const u = ease(progress(t, CUES.appsGrab + 0.1, CUES.appsDrop - CUES.appsGrab - 0.1));
  return { x: slotX(FROM) + (slotX(TO) - slotX(FROM)) * u + BOX / 2, y: ROW_Y + BOX / 2 - 6 * (step(t - CUES.appsGrab, lift) - step(t - CUES.appsDrop, lift)) };
}

export function Apps({ t }: { t: number }) {
  const drag = progress(t, CUES.appsGrab + 0.1, CUES.appsDrop - CUES.appsGrab - 0.1);
  return (
    <>
      <Header tab={0} />
      {APPS.map((app, i) => {
        let x = slotX(i), y = ROW_Y, scale = 1;
        if (i === FROM) {
          const p = draggedAt(t);
          x = p.x - BOX / 2;
          y = p.y - BOX / 2;
          scale = 1 + 0.08 * (step(t - CUES.appsGrab, lift) - step(t - CUES.appsDrop, lift));
        } else if (i > FROM && i <= TO) {
          // Cada vizinho dá um passo para a esquerda quando o arrastado passa por ele.
          const pass = CUES.appsGrab + 0.1 + (CUES.appsDrop - CUES.appsGrab - 0.1) * ((i - FROM - 0.5) / (TO - FROM));
          x = slotX(i) - SLOT * step(t - pass, { stiffness: 260, damping: 24 });
        }
        const active = i === FROM;
        return (
          <div key={app.key} style={{ position: 'absolute', left: x, top: y, width: BOX, height: BOX, borderRadius: 12, display: 'grid', placeItems: 'center', scale: String(scale), zIndex: active ? 2 : 1, background: active && drag < 1 ? C.selected : 'transparent', border: active ? `1px solid ${C.line}` : '1px solid transparent' }}>
            {app.icon(30)}
          </div>
        );
      })}
    </>
  );
}

// --- Controles: os blocos do ControlsTab (46 px, destaque quando ligados) e as barras de 36 px.
const TILE = { w: 112, gap: 10, y: HEADER + 4, h: 46 };
const tileX = (i: number) => (PANEL_SIZES.controls[0] - 4 * TILE.w - 3 * TILE.gap) / 2 + i * (TILE.w + TILE.gap);
const BAR = { x: tileX(0), w: 4 * TILE.w + 3 * TILE.gap, h: 36, y: [150, 194] };
const VOLUME = [0.33, 0.7] as const;

export const tileCenter = (i: number) => ({ x: tileX(i) + TILE.w / 2, y: TILE.y + TILE.h / 2 });
export const volumeAt = (t: number) => VOLUME[0] + (VOLUME[1] - VOLUME[0]) * ease(progress(t, CUES.sliderGrab + 0.06, CUES.sliderDrop - CUES.sliderGrab - 0.06));
/** A ponta da barra de volume (px da ilha) para o cursor segurar. */
export const volumeKnob = (t: number) => ({ x: BAR.x + BAR.w * volumeAt(t) - 10, y: BAR.y[0] + BAR.h / 2 });

function Tile({ x, label, detail, on, icon, accent, more = true }: { x: number; label: string; detail: string; on: number; icon: ReactNode; accent: string; more?: boolean }) {
  const lit = on > 0.5;
  const ink = lit ? C.page : C.fg;
  return (
    <div style={{ position: 'absolute', left: x, top: TILE.y, width: TILE.w }}>
      <div style={{ height: TILE.h, borderRadius: 12, display: 'flex', alignItems: 'center', background: lit ? accent : 'rgb(236 236 241 / 0.07)', color: ink, scale: String(1 - 0.05 * Math.sin(Math.PI * clamp01(on > 0 && on < 1 ? on : 0))) }}>
        <div style={{ flex: 1, display: 'grid', placeItems: 'center' }}><div style={{ width: 18, height: 18 }}>{icon}</div></div>
        {/* A setinha que abre a lista (ControlsTab.qml: 30 px, divisória de 1 px). */}
        {more ? (
          <div style={{ width: 30, height: '100%', display: 'flex', alignItems: 'center' }}>
            <div style={{ width: 1, height: TILE.h - 20, background: lit ? 'rgb(14 14 18 / 0.2)' : 'rgb(236 236 241 / 0.1)' }} />
            <svg width="12" height="12" viewBox="0 0 12 12" style={{ marginLeft: 8 }}><path d="m3 4.5 3 3 3-3" fill="none" stroke={ink} strokeWidth="1.4" strokeLinecap="round" strokeLinejoin="round" /></svg>
          </div>
        ) : null}
      </div>
      <div style={{ ...text(11, C.fg, 500), marginTop: 6, textAlign: 'center' }}>{label}</div>
      <div style={{ ...text(9, C.muted, 400), textAlign: 'center' }}>{detail}</div>
    </div>
  );
}

function Bar({ y, value, icon, accent }: { y: number; value: number; icon: ReactNode; accent: string }) {
  const fill = Math.max(28, BAR.w * value);
  return (
    <div style={{ position: 'absolute', left: BAR.x, top: y, width: BAR.w, height: BAR.h, borderRadius: 14, background: C.card, overflow: 'hidden' }}>
      <div style={{ position: 'absolute', left: 0, top: 0, bottom: 0, width: fill, borderRadius: 14, background: accent }} />
      <div style={{ position: 'absolute', left: 12, top: 9, width: 18, height: 18, color: fill > 30 ? C.page : C.fg }}>{icon}</div>
      <div style={{ position: 'absolute', right: 14, top: 0, height: BAR.h, display: 'flex', alignItems: 'center', ...text(12, C.fg, 600) }}>{Math.round(value * 100)}%</div>
    </div>
  );
}

export function Controls({ t }: { t: number }) {
  const copy = useCopy().controls;
  const accent = accentAt(t);
  const bt = progress(t, CUES.tileClick, 0.16);
  return (
    <>
      <Header tab={-1} panel="controls" />
      <Tile x={tileX(0)} label="Wi-Fi" detail={copy.home} on={1} icon={<IconWifi />} accent={accent} />
      <Tile x={tileX(1)} label="Bluetooth" detail={bt >= 0.5 ? copy.on : copy.off} on={bt} icon={<IconBluetooth />} accent={accent} />
      <Tile x={tileX(2)} label={copy.sound} detail={copy.headphones} on={1} icon={<IconSound />} accent={accent} />
      <Tile x={tileX(3)} label={copy.plane} detail={copy.off} on={0} icon={<IconPlane />} accent={accent} more={false} />
      <Bar y={BAR.y[0]} value={volumeAt(t)} icon={<IconSound />} accent={accent} />
      <Bar y={BAR.y[1]} value={0.8} icon={<IconSun />} accent={accent} />
    </>
  );
}

// --- Config › Aparência › Tema e cores, como no print (ref/config-tema.png), compacta.
const ROW = { x: 236, right: 610, y: [80, 116, 152, 188] };
const DOT = { d: 20, gap: 10 };
const dotX = (i: number) => ROW.right - 5 * DOT.d - 4 * DOT.gap + i * (DOT.d + DOT.gap) + DOT.d / 2;
/** Centro da bolinha da cor de destaque `i` (px da ilha). */
export const accentDot = (i: number) => ({ x: dotX(i), y: ROW.y[2] });

export function Config({ t }: { t: number }) {
  const copy = useCopy().config;
  const picked = accentIndex(t);
  const pickedAt = [...CUES.accentPicks].reverse().find((at) => t >= at) ?? -1;
  const pop = pickedAt < 0 ? 0 : Math.sin(Math.PI * progress(t, pickedAt, 0.18));
  const nav = copy.nav;
  const label = (y: number, s: string) => <div style={{ position: 'absolute', left: ROW.x, top: y - 9, ...text(13, C.fg, 500) }}>{s}</div>;
  return (
    <>
      <Header tab={-1} gear />
      <div style={{ position: 'absolute', left: 30, top: HEADER + 6, display: 'flex', alignItems: 'center', gap: 8, ...text(13, C.fg, 600) }}>
        <div style={{ width: 16, height: 16, color: C.fg }}><IconPalette /></div>{copy.section}
      </div>
      {nav.map((s, i) => (
        <div key={s} style={{ position: 'absolute', left: 40, top: HEADER + 32 + i * 28, width: 150, height: 26, borderRadius: 8, background: i === 0 ? C.selected : 'transparent', display: 'flex', alignItems: 'center', paddingLeft: 12, ...text(12, i === 0 ? C.fg : C.muted, 500) }}>{s}</div>
      ))}
      {label(ROW.y[0], copy.theme)}
      <div style={{ position: 'absolute', right: 30, top: ROW.y[0] - 13, display: 'flex', gap: 6 }}>
        {copy.themes.map((s, i) => (
          <div key={s} style={{ height: 26, borderRadius: 13, padding: '0 12px', display: 'grid', placeItems: 'center', background: i === 0 ? C.selected : C.field, ...text(11, i === 0 ? C.fg : C.muted, 500) }}>{s}</div>
        ))}
      </div>
      {label(ROW.y[1], copy.islandColor)}
      {['#0e0e12', '#141a2a', '#1a1a1d', '#121a16', '#000000'].map((c, i) => (
        <div key={c} style={{ position: 'absolute', left: dotX(i) - DOT.d / 2, top: ROW.y[1] - DOT.d / 2, width: DOT.d, height: DOT.d, borderRadius: DOT.d / 2, background: c, boxShadow: i === 0 ? `0 0 0 2px ${C.fg}` : `0 0 0 1px ${C.line}` }} />
      ))}
      {label(ROW.y[2], copy.accent)}
      {ACCENTS.map((c, i) => (
        <div key={c} style={{ position: 'absolute', left: dotX(i) - DOT.d / 2, top: ROW.y[2] - DOT.d / 2, width: DOT.d, height: DOT.d, borderRadius: DOT.d / 2, background: c, scale: i === picked ? String(1 + 0.15 * pop) : undefined, boxShadow: i === picked ? `0 0 0 2px ${C.island}, 0 0 0 4px ${C.fg}` : undefined }} />
      ))}
      {label(ROW.y[3], copy.transparency)}
      <div style={{ position: 'absolute', right: 30, top: ROW.y[3] - 13, display: 'flex', alignItems: 'center', gap: 14, ...text(12, C.fg, 500) }}>
        <div style={{ width: 26, height: 26, borderRadius: 13, background: C.field, display: 'grid', placeItems: 'center' }}>−</div>2%
        <div style={{ width: 26, height: 26, borderRadius: 13, background: C.field, display: 'grid', placeItems: 'center' }}>+</div>
      </div>
    </>
  );
}
