import { BUDGETS, DENSITIES, FLIGHT, type Budget } from './constants';

/** mulberry32 do zip: o próximo número em [0, 1). */
export function seededRandom(seed: number): () => number {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a) >>> 0;
    t = ((t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t) >>> 0;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

// Qual corrente leva a partícula e a sua faixa (só vale em voo, que o avatar não mostra).
function route(part: number, r: readonly number[]): [current: number, lane: number] {
  if (part === 0) return [0, r[1]];
  if (part === 1) return [0, r[0]];
  if (part === 2) return [1 + Math.min(2, Math.floor(r[1] * 3)), (r[1] * 3) % 1];
  return [4, r[1]];
}

/**
 * As partículas da alma formada (sem poeira), parte por parte, 12 floats cada:
 * aRand x4, aMeta x4, aFly x4. A mesma semente dá os mesmos números do app.
 */
export function buildAvatarSwarm(budget: Budget, seed = 1): { data: Float32Array; count: number } {
  const counts = BUDGETS[budget];
  const count = counts.reduce((sum, n) => sum + n, 0);
  const data = new Float32Array(count * 12);
  const next = seededRandom(seed);
  let i = 0;
  for (let part = 0; part < counts.length; part++) {
    const f = FLIGHT[part];
    for (let k = 0; k < counts[part]; k++, i++) {
      const r = [next(), next(), next(), next()];
      const [current, lane] = route(part, r);
      const w = next();
      const setOff = f.at + next() * f.spread;
      const flies = f.durMin + next() * (f.durMax - f.durMin);
      const restA = next();
      const restB = next();
      data.set([...r, part, w, current, lane, setOff, flies, restA, restB], i * 12);
    }
  }
  return { data, count };
}

export function densityOf(budget: Budget): number {
  return DENSITIES[budget];
}
