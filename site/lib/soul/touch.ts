import { TRAIL_N } from './constants';

const SPEED_EASE = 10; // 1/s, o quanto a velocidade medida segue o cursor
const SPEED_MAX = 8; // unidades de mundo/s no máximo que a esteira tira do cursor
const TRAIL_STEP = 0.06; // s entre amostras do caminho
const TRAIL_FADE = 0.45; // s para a esteira de uma amostra fechar

/** A caixa onde a alma é desenhada: px CSS e quantos por unidade de mundo. */
export interface View {
  width: number;
  height: number;
  pxPerUnit: number;
  yMid: number;
}

interface Sample {
  x: number;
  y: number;
  vx: number;
  vy: number;
  at: number;
}

/** O cursor sobre a alma: o caminho recente, por onde o shader empurra as partículas. */
export class Touch {
  private x = 0;
  private y = -100;
  private dx = 0;
  private dy = 0;
  private vx = 0;
  private vy = 0;
  private clock = 0;
  private sampledAt = 0;
  private seen = false;
  private samples: Sample[] = []; // a mais nova primeiro

  /** px lógicos a partir do canto superior esquerdo da caixa. */
  move(xPx: number, yPx: number, view: View): void {
    const x = (xPx - view.width / 2) / view.pxPerUnit;
    const y = view.yMid - (yPx - view.height / 2) / view.pxPerUnit; // a tela desce, a alma sobe
    if (this.seen) {
      this.dx += x - this.x;
      this.dy += y - this.y;
    }
    this.x = x;
    this.y = y;
    this.seen = true;
  }

  /** O cursor saiu: ao voltar, o salto até o novo ponto não conta como velocidade. */
  reset(): void {
    this.seen = false;
    this.dx = 0;
    this.dy = 0;
  }

  tick(dt: number): void {
    this.clock += dt;
    const k = Math.min(1, dt * SPEED_EASE);
    const step = Math.max(dt, 1e-3);
    this.vx += (this.dx / step - this.vx) * k;
    this.vy += (this.dy / step - this.vy) * k;
    this.dx = 0;
    this.dy = 0;
    if (this.clock - this.sampledAt < TRAIL_STEP) return;
    this.sampledAt = this.clock;
    const speed = Math.hypot(this.vx, this.vy);
    const cap = speed > SPEED_MAX ? SPEED_MAX / speed : 1;
    this.samples.unshift({ x: this.x, y: this.y, vx: this.vx * cap, vy: this.vy * cap, at: this.clock });
    this.samples.length = Math.min(this.samples.length, TRAIL_N - 1);
  }

  /** A mais nova primeiro, como uTrail: onde o cursor está, depois as amostras (8 x vec4). */
  trail(): Float32Array {
    const out = new Float32Array(TRAIL_N * 4);
    out.set([this.x, this.y, this.vx, this.vy], 0);
    for (let i = 1; i < TRAIL_N; i++) {
      const s = this.samples[i - 1];
      if (!s) {
        out.set([0, -100, 0, 0], i * 4);
        continue;
      }
      const fade = Math.exp(-(this.clock - s.at) / TRAIL_FADE);
      out.set([s.x, s.y, s.vx * fade, s.vy * fade], i * 4);
    }
    return out;
  }
}
