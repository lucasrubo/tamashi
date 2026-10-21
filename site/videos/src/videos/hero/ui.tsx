import { IconBell, IconGear, IconGrid, IconNote, IconSearch, IconSliders, IconWindows, UsageRings } from './icons';
import { C, FONT } from './theme';

export const text = (size: number, color: string = C.fg, weight = 500) => ({ fontFamily: FONT, fontSize: size, color, fontWeight: weight, lineHeight: 1.25, whiteSpace: 'nowrap' as const });

export const HEADER = 58; // altura da linha das abas na ilha aberta

/**
 * A linha de cima da ilha aberta: anéis do Claude, as quatro abas, os botões de painel
 * (Controles e o sino); relógio e engrenagem embaixo.
 */
export function Header({ tab, panel, gear = false }: { tab: number; panel?: 'controls' | 'bell'; gear?: boolean }) {
  const icons = [IconWindows, IconGrid, IconNote, IconSearch];
  const button = (on: boolean, base = 'transparent') => ({ width: 34, height: 34, borderRadius: 17, display: 'grid', placeItems: 'center', background: on ? C.selected : base, color: on ? C.fg : C.muted });
  return (
    <>
      <div style={{ position: 'absolute', left: 16, top: 13, width: 30, height: 30, borderRadius: 15, background: C.field, display: 'grid', placeItems: 'center' }}><UsageRings size={22} session={0.34} week={0.43} /></div>
      <div style={{ position: 'absolute', left: 0, right: 0, top: 11, display: 'flex', justifyContent: 'center', gap: 6 }}>
        {icons.map((Icon, i) => <div key={i} style={button(i === tab)}><div style={{ width: 18, height: 18 }}><Icon /></div></div>)}
      </div>
      <div style={{ position: 'absolute', right: 56, top: 11, ...button(panel === 'controls', C.field) }}><div style={{ width: 18, height: 18 }}><IconSliders /></div></div>
      <div style={{ position: 'absolute', right: 16, top: 11, ...button(panel === 'bell', C.field) }}><div style={{ width: 18, height: 18 }}><IconBell /></div></div>
      <div style={{ position: 'absolute', left: 18, bottom: 14, ...text(13, C.fg, 600) }}>14:44</div>
      <div style={{ position: 'absolute', right: 12, bottom: 8, ...button(gear), width: 28, height: 28 }}><div style={{ width: 16, height: 16 }}><IconGear /></div></div>
    </>
  );
}
