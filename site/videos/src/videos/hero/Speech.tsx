import { Easing } from 'remotion';
import { swapIn } from '../../kit/move';
import { clamp01 } from '../../kit/time';
import { SPEECH } from './cues';
import { useCopy } from './copy';
import { C, FONT } from './theme';

// A fala da Tama: ela é uma alma, então nada de caixa de chat. As palavras flutuam numa
// névoa clara, surgem do desfoque com o brilho da cor dela e respiram devagar; três
// brasas sobem dela até a fala, no lugar da ponta de um balão.

const land = Easing.bezier(0.22, 1, 0.36, 1);
const WORD = 0.08; // s entre uma palavra e a próxima

/** Brasas que sobem da Tama (`from`) até o começo da fala, uma atrás da outra, em loop. */
function Embers({ t, from, to, glow, alpha }: { t: number; from: { x: number; y: number }; to: { x: number; y: number }; glow: string; alpha: number }) {
  return (
    <>
      {[0, 1, 2].map((k) => {
        const u = ((t * 0.55 + k / 3) % 1 + 1) % 1;
        const x = from.x + (to.x - from.x) * u + 10 * Math.sin(u * Math.PI * 2 + k);
        const y = from.y + (to.y - from.y) * u - 14 * Math.sin(u * Math.PI);
        const r = 5 - 2.5 * u;
        const a = alpha * Math.sin(Math.PI * u);
        return <div key={k} style={{ position: 'absolute', left: x - r, top: y - r, width: 2 * r, height: 2 * r, borderRadius: r, background: '#ffffff', opacity: a, boxShadow: `0 0 ${10 + 6 * (1 - u)}px ${3}px ${glow}` }} />;
      })}
    </>
  );
}

export function Speech({ t, x, y, from, glow, size = 34, maxWidth = 660 }: { t: number; x: number; y: number; from: { x: number; y: number }; glow: string; size?: number; maxWidth?: number }) {
  const copy = useCopy();
  const index = SPEECH.findIndex((s) => t >= s.from - 0.3 && t < s.to + 0.3);
  if (index < 0) return null;
  const line = SPEECH[index];
  const box = swapIn(t, line.from - 0.3, line.to, 0.1, 0.3);
  if (!box.visible) return null;
  const words = copy.speech[index].split(' ');
  const start = line.from + 0.1;
  const breathe = 6 * Math.sin(t * 1.4);
  return (
    <>
      <Embers t={t} from={from} to={{ x: x + 10, y: y + size * 1.8 + breathe }} glow={glow} alpha={box.opacity} />
      <div style={{ position: 'absolute', left: x, top: y + breathe, maxWidth, textWrap: 'balance', opacity: box.opacity, filter: box.filter }}>
        {/* Um véu que desfoca e escurece o que estiver atrás (onda, ilha, painel), com as bordas
            sumindo num degradê: lê bem em cima de qualquer coisa e não vira caixa. */}
        <div style={{ position: 'absolute', inset: '-60px -90px', backdropFilter: 'blur(22px) brightness(0.55)', background: 'rgb(6 6 10 / 0.25)', maskImage: 'radial-gradient(closest-side, #000 55%, transparent)' }} />
        <div style={{ position: 'relative', fontFamily: FONT, fontSize: size, fontWeight: 400, lineHeight: 1.35, letterSpacing: '0.005em', color: C.fg, textShadow: `0 0 18px ${glow}, 0 0 2px rgb(0 0 0 / 0.6)` }}>
          {words.map((w, i) => {
            const u = land(clamp01((t - start - i * WORD) / 0.4));
            // Cada palavra já ocupa o lugar dela: a fala não muda de tamanho enquanto surge.
            return (
              <span key={i}>
                <span style={{ display: 'inline-block', opacity: u, filter: u < 1 ? `blur(${(1 - u) * 10}px)` : undefined, translate: `0 ${(1 - u) * -10}px` }}>{w}</span>
                {i < words.length - 1 ? ' ' : ''}
              </span>
            );
          })}
        </div>
      </div>
    </>
  );
}
