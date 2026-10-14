// Constantes da alma (orçamentos de partículas, tempos); iguais às do app (src/soul/soul_constants.h).

export type Budget = 'full' | 'lite' | 'tiny';

export const TRAIL_N = 8;
/** Relógio do fogo em que a última partícula pousa: a alma já começa formada. */
export const ASSEMBLY_END = 8.6;
/** O quadro da alma em unidades de mundo; ela cabe na caixa o maior que ele deixa. */
export const FRAME = { bottom: -2.0, top: 9.0, minWidth: 5.6 } as const;
export const TINT_SETTLE = 4.3;
export const TINT_HURRY = 3.0;

/** Quando e por quanto tempo cada parte (core, halo, flame, smoke, ember) voa; só entra na semente. */
export const FLIGHT = [
  { at: 0.0, spread: 1.4, durMin: 2.0, durMax: 2.8 },
  { at: 1.4, spread: 1.0, durMin: 2.0, durMax: 2.6 },
  { at: 2.0, spread: 2.4, durMin: 2.0, durMax: 2.8 },
  { at: 4.0, spread: 1.6, durMin: 2.2, durMax: 3.0 },
  { at: 4.4, spread: 1.8, durMin: 1.6, durMax: 2.2 },
] as const;

/** Partículas por parte: core, halo, flame, smoke, ember. */
export const BUDGETS: Record<Budget, readonly number[]> = {
  full: [16000, 1500, 46000, 14000, 350],
  lite: [6000, 600, 16000, 5000, 200],
  tiny: [2000, 200, 5300, 1650, 120],
};

/** O quanto cada partícula é desenhada mais clara, para compensar serem menos. */
export const DENSITIES: Record<Budget, number> = { full: 1.0, lite: 2.8, tiny: 13.0 };
