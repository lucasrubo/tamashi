import { DURATION } from './cues';

// Papel de parede próprio do filme: uma onda de luz sobre preto, quente no vale e fria
// nas pontas. A onda respira uma vez por filme, então o último quadro é igual ao primeiro.

const W = 1920, H = 1080;

function wave(t: number, lift = 0) {
  const p = (2 * Math.PI * t) / DURATION;
  const a = 18 * Math.sin(p), b = 14 * Math.sin(p + 2.1);
  const y = (v: number) => v + lift;
  return `M-80 ${y(660 + b)} C 300 ${y(560 + a)}, 620 ${y(600 - b)}, 900 ${y(760 + a)} S 1500 ${y(600 + b)}, 2000 ${y(640 - a)}`;
}

/** A altura do vale, para o ponto quente seguir a onda. */
const wavey = (t: number) => 760 + 18 * Math.sin((2 * Math.PI * t) / DURATION);

export function Wallpaper({ t }: { t: number }) {
  const line = wave(t);
  const body = `${line} L 2000 ${H + 40} L -80 ${H + 40} Z`;
  return (
    // Desenhado em 1920x1080; noutro formato (o vertical do celular) cobre o quadro pelo centro,
    // e o vale quente da onda fica no meio.
    <svg width="100%" height="100%" viewBox={`0 0 ${W} ${H}`} preserveAspectRatio="xMidYMid slice" style={{ position: 'absolute', inset: 0 }}>
      <defs>
        <linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0" stopColor="#0b0b10" />
          <stop offset="1" stopColor="#101119" />
        </linearGradient>
        {/* Frio nas pontas, quente no vale (x ~ 900). */}
        <linearGradient id="rim" x1="0" y1="0" x2={W} y2="0" gradientUnits="userSpaceOnUse">
          <stop offset="0" stopColor="#6f86ff" />
          <stop offset="0.3" stopColor="#dfe6ff" />
          <stop offset="0.47" stopColor="#ffc58a" />
          <stop offset="0.62" stopColor="#f2f0ff" />
          <stop offset="1" stopColor="#7a8cff" />
        </linearGradient>
        <linearGradient id="fall" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0" stopColor="#3a322b" stopOpacity="0.95" />
          <stop offset="0.35" stopColor="#0c0c12" stopOpacity="1" />
          <stop offset="1" stopColor="#060609" stopOpacity="1" />
        </linearGradient>
        {/* Região do filtro em px do quadro inteiro: em % da caixa da onda, a borda do blur aparece. */}
        <filter id="bloom" filterUnits="userSpaceOnUse" x="-300" y="-300" width={W + 600} height={H + 600}><feGaussianBlur stdDeviation="46" /></filter>
        <filter id="glow" filterUnits="userSpaceOnUse" x="-300" y="-300" width={W + 600} height={H + 600}><feGaussianBlur stdDeviation="12" /></filter>
        <filter id="hot" filterUnits="userSpaceOnUse" x="-300" y="-300" width={W + 600} height={H + 600}><feGaussianBlur stdDeviation="70" /></filter>
        <filter id="soft"><feGaussianBlur stdDeviation="1.2" /></filter>
      </defs>
      <rect width={W} height={H} fill="url(#sky)" />
      {/* Uma onda mais alta e apagada atrás dá profundidade. */}
      <path d={wave(t + DURATION / 3, -170)} fill="none" stroke="url(#rim)" strokeWidth="40" opacity="0.07" filter="url(#bloom)" />
      <path d={line} fill="none" stroke="url(#rim)" strokeWidth="150" opacity="0.6" filter="url(#bloom)" />
      <path d={body} fill="url(#fall)" />
      {/* O ponto quente do vale, em cima da linha. */}
      <ellipse cx={890} cy={wavey(t) - 6} rx={300} ry={38} fill="#ffb27a" opacity="0.4" filter="url(#hot)" />
      <path d={line} fill="none" stroke="url(#rim)" strokeWidth="26" opacity="0.95" filter="url(#glow)" />
      <path d={line} fill="none" stroke="url(#rim)" strokeWidth="3.2" filter="url(#soft)" />
    </svg>
  );
}
