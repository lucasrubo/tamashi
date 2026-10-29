import { C } from './theme';

// Os ícones da barra da ilha, redesenhados dos prints (traço fino, cor muted).
const stroke = { fill: 'none', stroke: 'currentColor', strokeWidth: 1.6, strokeLinecap: 'round', strokeLinejoin: 'round' } as const;

export const IconWindows = () => (
  <svg viewBox="0 0 20 20" width="100%" height="100%"><rect x="3" y="6.5" width="10" height="10" rx="2" {...stroke} /><path d="M7 6.5V5a2 2 0 0 1 2-2h6a2 2 0 0 1 2 2v6a2 2 0 0 1-2 2h-2" {...stroke} /></svg>
);
export const IconGrid = () => (
  <svg viewBox="0 0 20 20" width="100%" height="100%">{[[4, 4], [11, 4], [4, 11], [11, 11]].map(([x, y]) => <rect key={`${x}-${y}`} x={x} y={y} width="5" height="5" rx="1.3" {...stroke} />)}</svg>
);
export const IconNote = () => (
  <svg viewBox="0 0 20 20" width="100%" height="100%"><path d="M4 6a2 2 0 0 1 2-2h8a2 2 0 0 1 2 2v5l-5 5H6a2 2 0 0 1-2-2Z M11 16v-3a2 2 0 0 1 2-2h3" {...stroke} /></svg>
);
export const IconSearch = () => (
  <svg viewBox="0 0 20 20" width="100%" height="100%"><circle cx="9" cy="9" r="5" {...stroke} /><path d="m13 13 3.5 3.5" {...stroke} /></svg>
);
export const IconGear = () => (
  <svg viewBox="0 0 20 20" width="100%" height="100%">
    <circle cx="10" cy="10" r="2.4" {...stroke} />
    <path d="M8.6 2.8h2.8l.5 2.1 1.4.8 2-.7 1.4 2.4-1.6 1.5v1.6l1.6 1.5-1.4 2.4-2-.7-1.4.8-.5 2.1H8.6l-.5-2.1-1.4-.8-2 .7-1.4-2.4 1.6-1.5V9.4L3.3 7.9l1.4-2.4 2 .7 1.4-.8Z" {...stroke} />
  </svg>
);
export const IconWeb = () => (
  <svg viewBox="0 0 20 20" width="100%" height="100%"><path d="M6 14 14 6M8 6h6v6" {...stroke} /></svg>
);

/** O asterisco do Claude como em qml/island/ClaudeGlyph.qml: 8 gotas a partir do centro exato. */
export function ClaudeGlyph({ size, rotate = 0, color = C.claude }: { size: number | string; rotate?: number; color?: string }) {
  const r = 50, b = r * 0.2, cy = -r + b, a = 0.45;
  const petal = `M0 ${-r * 0.08} Q${b * 0.25} ${-r * 0.4} ${b * Math.cos(a)} ${cy + b * Math.sin(a)} A${b} ${b} 0 1 0 ${-b * Math.cos(a)} ${cy + b * Math.sin(a)} Q${-b * 0.25} ${-r * 0.4} 0 ${-r * 0.08}Z`;
  return (
    <svg viewBox="-50 -50 100 100" width={size} height={size} style={{ rotate: `${rotate}deg`, flex: 'none' }}>
      {Array.from({ length: 8 }, (_, k) => <path key={k} d={petal} fill={color} transform={`rotate(${k * 45})`} />)}
    </svg>
  );
}

/** O uso do Claude em dois anéis (qml/tabs/UsageRings.qml): fora a sessão de 5 h, dentro a semana. */
export function UsageRings({ size, session, week }: { size: number; session: number; week: number }) {
  const c = 10, lw = 2.2;
  const ring = (r: number, v: number) => {
    const len = 2 * Math.PI * r;
    return (
      <g key={r}>
        <circle cx={c} cy={c} r={r} fill="none" stroke="rgb(255 255 255 / 0.2)" strokeWidth={lw} />
        <circle cx={c} cy={c} r={r} fill="none" stroke={C.claude} strokeWidth={lw} strokeLinecap="round" strokeDasharray={`${len * v} ${len}`} transform={`rotate(-90 ${c} ${c})`} />
      </g>
    );
  };
  return <svg viewBox="0 0 20 20" width={size} height={size}>{ring(c - lw / 2, session)}{ring(c - lw * 2.1, week)}</svg>;
}

export const IconBell = () => (
  <svg viewBox="0 0 20 20" width="100%" height="100%"><path d="M6 13.5V9a4 4 0 0 1 8 0v4.5l1.3 1.5H4.7Z M8.4 16.6a1.8 1.8 0 0 0 3.2 0" {...stroke} /></svg>
);

/** Uma pasta amarela, o item fixado na bolha da esquerda. */
export const AppFolder = ({ size }: { size: number }) => (
  <svg viewBox="0 0 20 20" width={size} height={size}>
    <path d="M2 5.5A1.5 1.5 0 0 1 3.5 4h4l1.6 1.8h7.4A1.5 1.5 0 0 1 18 7.3V8H2Z" fill="#e8a92c" />
    <rect x="2" y="7" width="16" height="9.5" rx="1.5" fill="#f7c948" />
  </svg>
);

/** Ícone genérico de captura de tela (um recorte com cantos), para a notificação. */
export const AppSnip = ({ size }: { size: number }) => (
  <svg viewBox="0 0 20 20" width={size} height={size}>
    <rect x="2" y="2" width="16" height="16" rx="3.5" fill="#2b4c86" />
    <path d="M6 9V6h3M14 11v3h-3" fill="none" stroke="#9cc3ff" strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round" />
  </svg>
);

/** Ícone da Calculadora, redesenhado: um quadro azul com teclas. */
export const AppCalc = ({ size }: { size: number }) => (
  <svg viewBox="0 0 20 20" width={size} height={size}>
    <rect x="3" y="2" width="14" height="16" rx="2" fill="#3b78d8" />
    <rect x="5" y="4" width="10" height="3" rx="0.6" fill="#cfe1fb" />
    {[0, 1, 2].map((r) => [0, 1, 2].map((c) => <rect key={`${r}-${c}`} x={5 + c * 3.6} y={8.6 + r * 3} width="2.6" height="2.2" rx="0.4" fill="#e9f1fd" />))}
  </svg>
);

export const IconSliders = () => (
  <svg viewBox="0 0 20 20" width="100%" height="100%"><path d="M4 6h7M15 6h1M4 14h1M9 14h7" {...stroke} /><circle cx="13" cy="6" r="2" {...stroke} /><circle cx="7" cy="14" r="2" {...stroke} /></svg>
);
export const IconWifi = () => (
  <svg viewBox="0 0 20 20" width="100%" height="100%"><path d="M3 8.5a10 10 0 0 1 14 0M5.6 11.2a6.3 6.3 0 0 1 8.8 0M8.2 13.9a2.6 2.6 0 0 1 3.6 0" {...stroke} /><circle cx="10" cy="16" r="0.9" fill="currentColor" /></svg>
);
export const IconBluetooth = () => (
  <svg viewBox="0 0 20 20" width="100%" height="100%"><path d="m6 7 8 6-4 3.5v-13L14 7l-8 6" {...stroke} /></svg>
);
export const IconSound = () => (
  <svg viewBox="0 0 20 20" width="100%" height="100%"><path d="M4 8h2.5L10 5v10l-3.5-3H4Z M13 7.5a3.5 3.5 0 0 1 0 5M15 5.5a6.3 6.3 0 0 1 0 9" {...stroke} /></svg>
);
export const IconPlane = () => (
  <svg viewBox="0 0 20 20" width="100%" height="100%"><path d="M10 3c.8 0 1.2 1 1.2 2v3.2L17 11.5V13l-5.8-1.8V14l1.8 1.4V17L10 16l-3 1v-1.6L8.8 14v-2.8L3 13v-1.5l5.8-3.3V5c0-1 .4-2 1.2-2Z" {...stroke} /></svg>
);
export const IconSun = () => (
  <svg viewBox="0 0 20 20" width="100%" height="100%"><circle cx="10" cy="10" r="3.2" {...stroke} /><path d="M10 2.5v1.6M10 15.9v1.6M2.5 10h1.6M15.9 10h1.6M4.7 4.7l1.1 1.1M14.2 14.2l1.1 1.1M4.7 15.3l1.1-1.1M14.2 5.8l1.1-1.1" {...stroke} /></svg>
);
export const IconPalette = () => (
  <svg viewBox="0 0 20 20" width="100%" height="100%"><path d="M10 3a7 7 0 1 0 0 14c1 0 1.5-.7 1.5-1.4 0-1.2-1-1.4-1-2.4 0-.8.6-1.2 1.4-1.2H14a3 3 0 0 0 3-3C17 5.6 13.9 3 10 3Z" {...stroke} /><circle cx="6.8" cy="9" r="0.9" fill="currentColor" /><circle cx="9.5" cy="6.4" r="0.9" fill="currentColor" /><circle cx="13" cy="7" r="0.9" fill="currentColor" /></svg>
);

/** Apps genéricos para a fileira de fixados (nada de marca de terceiros). */
export const AppTerminal = ({ size }: { size: number }) => (
  <svg viewBox="0 0 20 20" width={size} height={size}><rect x="2" y="3" width="16" height="14" rx="2.5" fill="#1f2430" stroke="#3a4152" /><path d="m5.5 8 2.5 2-2.5 2M9.5 12.5h4" fill="none" stroke="#9fe0b8" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round" /></svg>
);
export const AppBrowser = ({ size }: { size: number }) => (
  <svg viewBox="0 0 20 20" width={size} height={size}><circle cx="10" cy="10" r="8" fill="#2f7de1" /><path d="M2.5 10h15M10 2c2.3 2.2 3.3 5 3.3 8S12.3 15.8 10 18M10 2C7.7 4.2 6.7 7 6.7 10s1 5.8 3.3 8" fill="none" stroke="#cfe3ff" strokeWidth="1.1" /></svg>
);
export const AppNotes = ({ size }: { size: number }) => (
  <svg viewBox="0 0 20 20" width={size} height={size}><path d="M3 4.5A1.5 1.5 0 0 1 4.5 3h11A1.5 1.5 0 0 1 17 4.5V13l-4 4H4.5A1.5 1.5 0 0 1 3 15.5Z" fill="#f4c542" /><path d="M13 17v-2.5a1.5 1.5 0 0 1 1.5-1.5H17" fill="#d9a92a" /><path d="M6 7.5h8M6 10.5h6" stroke="#8a6a12" strokeWidth="1.1" strokeLinecap="round" /></svg>
);
export const AppMusic = ({ size }: { size: number }) => (
  <svg viewBox="0 0 20 20" width={size} height={size}><rect x="2" y="2" width="16" height="16" rx="4" fill="#e0566b" /><path d="M8 13.5V6l6-1.5v7.5" fill="none" stroke="#fff" strokeWidth="1.4" strokeLinecap="round" strokeLinejoin="round" /><circle cx="6.8" cy="13.6" r="1.6" fill="#fff" /><circle cx="12.8" cy="12.1" r="1.6" fill="#fff" /></svg>
);
