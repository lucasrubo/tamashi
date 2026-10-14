import { TINT_HURRY, TINT_SETTLE } from './constants';
import { paletteOf, type Palette } from './palettes';
import type { AvatarState } from './states';

const MOOD_EASE = 1.5; // 1/s

/** A cor nova sobe do coração pelo fogo (o shader faz isso, de was, to e since). */
export class Tint {
  private wasName: string;
  private toName: string;
  private next = '';
  since = TINT_SETTLE; // s desde que a troca começou: uShift

  constructor(start: string) {
    paletteOf(start);
    this.wasName = start;
    this.toName = start;
  }

  get was(): Palette {
    return paletteOf(this.wasName);
  }

  get to(): Palette {
    return paletteOf(this.toName);
  }

  /** Uma troca pedida enquanto outra corre espera e apressa a que está em curso. */
  pick(name: string): void {
    paletteOf(name);
    this.next = name === this.toName ? '' : name;
    if (this.since >= TINT_SETTLE) this.begin();
  }

  tick(dt: number): void {
    this.since = Math.min(TINT_SETTLE, this.since + dt * (this.next ? TINT_HURRY : 1));
    if (this.since >= TINT_SETTLE) this.begin();
  }

  private begin(): void {
    if (!this.next) return;
    this.wasName = this.toName;
    this.toName = this.next;
    this.next = '';
    this.since = 0;
  }
}

export interface Drive {
  energy: number;
  pace: number;
}

/** Energia e ritmo do fogo, suaves rumo aos do estado novo: nunca um salto. */
export class Mood {
  private now: Drive;
  private target: Drive;

  constructor(start: AvatarState) {
    this.now = { energy: start.energy, pace: start.pace };
    this.target = { ...this.now };
  }

  aim(state: AvatarState): void {
    this.target = { energy: state.energy, pace: state.pace };
  }

  tick(dt: number): Drive {
    const k = 1 - Math.exp(-dt * MOOD_EASE);
    this.now.energy += (this.target.energy - this.now.energy) * k;
    this.now.pace += (this.target.pace - this.now.pace) * k;
    return { ...this.now };
  }
}

/** Brilho extra (cursor em cima, voz): sobe rápido rumo a `aim` e assenta devagar. */
export class Glow {
  aim = 0;
  private now = 0;

  tick(dt: number): number {
    const rate = this.aim > this.now ? 12 : 3; // 1/s, como o nível do SoulItem
    this.now += (this.aim - this.now) * Math.min(1, dt * rate);
    return this.now;
  }
}
