import { step } from '../../kit/spring';
import { move, swapIn } from '../../kit/move';
import { CUES } from './cues';
import { NOTIF, NotifList, notifFrom } from './Island';
import { accentAt, C, ISLAND_SPRING } from './theme';
import { bandOf, useLayout, type Layout } from './layout';
import { text } from './ui';
import { useCopy } from './copy';

// O widget de borda: clique direito no sino, o menu "Enviar Notificações para" escolhe
// um canto, e o painel sai da ilha e passa a morar na borda (qml/island/SendMenu.qml, EdgeWidget.qml).

const MENU = { w: 250, h: 168, cellW: 44, cellH: 30 };
const SPOTS = ['top-left', 'top', 'top-right', 'left', '', 'right', 'bottom-left', 'bottom', 'bottom-right'] as const;
// Embaixo à direita: em cima, o painel esbarraria nas bolhas da ilha.
const TARGET = 'bottom-right';
const PANEL = { w: 500, h: 150, padX: 16, padY: 20 };

/**
 * Onde o menu abre no quadro: junto do clique, como o openFor do QML, com o título fora do
 * cursor, e sem sair da tela (no celular o sino fica perto da borda direita).
 */
export function menuAt(click: { x: number; y: number }, L: Layout) {
  const maxX = L.W - bandOf(L) - 8 - MENU.w * L.zoom;
  return { x: Math.min(click.x + 16, maxX), y: click.y + 22 };
}

/** Centro da casa do canto escolhido, no quadro (medidas do SendMenu.qml). */
export function targetCell(click: { x: number; y: number }, L: Layout) {
  const m = menuAt(click, L);
  const boxX = 4 + (MENU.w - 8 - (3 * MENU.cellW + 12)) / 2;
  const i = SPOTS.indexOf(TARGET);
  const x = boxX + 6 + (i % 3) * MENU.cellW + MENU.cellW / 2;
  const y = 8 + 24 + 6 + Math.floor(i / 3) * MENU.cellH + MENU.cellH / 2;
  return { x: m.x + x * L.zoom, y: m.y + y * L.zoom };
}

export function SendMenu({ t, click }: { t: number; click: { x: number; y: number } }) {
  const L = useLayout();
  const copy = useCopy().send;
  const s = swapIn(t, CUES.menuOpen - 0.18, CUES.sendClick, 0.18, 0.08);
  if (!s.visible) return null;
  const m = menuAt(click, L);
  const hover = t >= CUES.menuHover;
  return (
    <div style={{ position: 'absolute', left: m.x, top: m.y, width: MENU.w, height: MENU.h, scale: String(L.zoom), transformOrigin: '0 0', opacity: s.opacity, filter: s.filter, borderRadius: 12, background: '#0c0c0f', border: '1px solid rgb(236 236 241 / 0.1)', boxShadow: '0 16px 40px -16px rgb(0 0 0 / 0.7)' }}>
      <div style={{ position: 'absolute', left: 14, top: 8, height: 24, display: 'flex', alignItems: 'center', ...text(11, C.muted, 500) }}>{copy.title}</div>
      <div style={{ position: 'absolute', left: 4 + (MENU.w - 8 - 144) / 2, top: 32, width: 144, height: 102, borderRadius: 10, background: 'rgb(236 236 241 / 0.04)', border: '1px solid rgb(236 236 241 / 0.12)', display: 'grid', gridTemplateColumns: `repeat(3, ${MENU.cellW}px)`, gridAutoRows: MENU.cellH, padding: 6, boxSizing: 'border-box', placeContent: 'center' }}>
        {SPOTS.map((spot, i) => {
          const island = spot === 'top';
          const on = hover && spot === TARGET;
          return (
            <div key={i} style={{ display: 'grid', placeItems: 'center' }}>
              {spot ? <div style={{ width: island ? 22 : on ? 12 : 8, height: island ? 9 : on ? 8 : 6, borderRadius: 5, background: on ? accentAt(t) :island ? 'rgb(236 236 241 / 0.55)' : 'rgb(236 236 241 / 0.2)' }} /> : null}
            </div>
          );
        })}
      </div>
      <div style={{ position: 'absolute', left: 0, right: 0, top: 140, height: 20, display: 'grid', placeItems: 'center', ...text(11, hover ? C.fg : C.muted, 500) }}>
        {hover ? copy.hover : copy.pick}
      </div>
    </div>
  );
}

/** O arco no meio da faixa da moldura, seguindo a curva do canto de baixo à direita da tela. */
function CornerMark({ right, bottom, band, opacity, zoom }: { right: number; bottom: number; band: number; opacity: number; zoom: number }) {
  const R = 25 * zoom; // raio do canto da tela (FRAME.radius)
  const cx = right - R, cy = bottom - R, rr = R + band / 2;
  const at = (deg: number) => [cx + rr * Math.cos((deg * Math.PI) / 180), cy + rr * Math.sin((deg * Math.PI) / 180)];
  const [x0, y0] = at(8), [x1, y1] = at(82);
  return (
    <svg width="100%" height="100%" style={{ position: 'absolute', inset: 0, opacity }}>
      <path d={`M${x0} ${y0} A${rr} ${rr} 0 0 1 ${x1} ${y1}`} fill="none" stroke="#e5484d" strokeWidth={4} strokeLinecap="round" />
    </svg>
  );
}

/** O painel no canto de baixo à direita: cresce de dentro da moldura e volta para ela. */
export function EdgeWidget({ t, cx, W, H, band }: { t: number; cx: number; W: number; H: number; band: number }) {
  const open = step(t - CUES.sendClick - 0.12, ISLAND_SPRING) - step(t - CUES.widgetClose, ISLAND_SPRING);
  const L = useLayout(), Z = L.zoom;
  const pw = PANEL.w * Z, ph = PANEL.h * Z;
  const right = W - band, bottom = H - band;
  const to = { x: right - pw + PANEL.padX * Z, y: bottom - ph + PANEL.padY * Z };
  const from = notifFrom(cx, Z);
  const travel = move(t, CUES.sendClick, { ...from, w: 0, h: 0 }, { ...to, w: 0, h: 0 });
  const content = swapIn(t, CUES.sendClick - 0.2, CUES.widgetClose + 0.05, 0, 0.16);
  const r = 22 * Z, f = 14 * Z;
  // Recolhido, o painel vira um arco na curva do canto da moldura (vermelho: notificação não vista).
  // Some junto com a ilha no fim, para o loop fechar.
  const mark = Math.min(1, Math.max(0, (t - CUES.widgetClose - 0.25) / 0.2)) * (1 - Math.min(1, Math.max(0, (t - CUES.islandOut) / 0.25)));
  return (
    <>
      {open > 0.002 ? (
        <div style={{ position: 'absolute', left: right - pw * open, top: bottom - ph * open, width: pw * open, height: ph * open, background: C.island, borderRadius: `${r}px 0 0 0`, boxShadow: '0 -16px 40px -16px rgb(0 0 0 / 0.7)' }}>
          {/* Os dois arcos para dentro da moldura: embaixo à esquerda e em cima à direita. */}
          <svg width={f} height={f} viewBox="0 0 14 14" style={{ position: 'absolute', left: -f, bottom: 0 }}><path d="M0 14H14V0A14 14 0 0 1 0 14Z" fill={C.island} /></svg>
          <svg width={f} height={f} viewBox="0 0 14 14" style={{ position: 'absolute', right: 0, top: -f }}><path d="M0 14H14V0A14 14 0 0 1 0 14Z" fill={C.island} /></svg>
        </div>
      ) : null}
      {content.visible && t >= CUES.sendClick ? (
        <div style={{ position: 'absolute', left: travel.x, top: travel.y, width: NOTIF.w, height: NOTIF.h, scale: String(Z), transformOrigin: '0 0', opacity: content.opacity, filter: content.filter }}>
          <NotifList />
        </div>
      ) : null}
      {mark > 0 ? <CornerMark right={right} bottom={bottom} band={band} opacity={mark} zoom={Z} /> : null}
    </>
  );
}
