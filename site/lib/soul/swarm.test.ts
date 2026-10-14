import { describe, expect, it } from 'vitest';
import { buildAvatarSwarm, densityOf } from './swarm';

// Saída de `tamashi --soul-dump tiny 3` do app em C++.
const DUMP = [
  [0.627073944, 0.00273572118, 0.527447045, 0.981050968, 0, 0.968377888, 0, 0.00273572118, 0.393544912, 2.49027109, 0.72074312, 0.425796956],
  [0.994822919, 0.455271125, 0.488788307, 0.138933584, 0, 0.403744757, 0, 0.455271125, 0.346533448, 2.12359452, 0.489143908, 0.0673698857],
  [0.394619316, 0.767108023, 0.285861671, 0.190873578, 0, 0.0427297093, 0, 0.767108023, 0.59833473, 2.47230601, 0.798684239, 0.29486987],
];

describe('buildAvatarSwarm', () => {
  it('bate com o app nas três primeiras partículas de tiny', () => {
    const { data } = buildAvatarSwarm('tiny');
    DUMP.forEach((row, i) =>
      row.forEach((v, j) => expect(Math.abs(data[i * 12 + j] - v)).toBeLessThan(1e-6)),
    );
  });

  it('conta as partículas de cada orçamento', () => {
    expect(buildAvatarSwarm('full').count).toBe(77850);
    expect(buildAvatarSwarm('lite').count).toBe(27800);
    const tiny = buildAvatarSwarm('tiny');
    expect(tiny.count).toBe(9270);
    expect(tiny.data.length).toBe(9270 * 12);
  });

  it('marca cada partícula com a sua parte', () => {
    const { data } = buildAvatarSwarm('tiny');
    expect(data[2000 * 12 + 4]).toBe(1);
    expect(data[9269 * 12 + 4]).toBe(4);
  });

  it('é determinística por semente', () => {
    expect(buildAvatarSwarm('tiny', 7).data).toEqual(buildAvatarSwarm('tiny', 7).data);
    expect(buildAvatarSwarm('tiny', 7).data).not.toEqual(buildAvatarSwarm('tiny', 1).data);
  });

  it('densidade por orçamento', () => {
    expect([densityOf('full'), densityOf('lite'), densityOf('tiny')]).toEqual([1, 2.8, 13]);
  });
});
