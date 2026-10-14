import { describe, expect, it } from 'vitest';
import { PALETTES } from './palettes';
import { STATES, stateOf } from './states';
import { Glow, Mood, Tint } from './tint';
import { Touch } from './touch';

describe('Tint', () => {
  it('começa assentada na cor inicial', () => {
    const tint = new Tint('white');
    expect(tint.to).toBe(PALETTES.white);
    expect(tint.since).toBeGreaterThanOrEqual(4.3);
  });

  it('troca de cor e conta o tempo desde a troca', () => {
    const tint = new Tint('white');
    tint.pick('red');
    expect(tint.was).toBe(PALETTES.white);
    expect(tint.to).toBe(PALETTES.red);
    expect(tint.since).toBe(0);
    tint.tick(1);
    expect(tint.since).toBe(1);
    tint.tick(1);
    expect(tint.since).toBe(2);
  });

  it('enfileira a troca pedida durante outra e a apressa', () => {
    const tint = new Tint('white');
    tint.pick('red');
    tint.tick(1);
    tint.pick('blue');
    expect(tint.to).toBe(PALETTES.red);
    tint.tick(1); // apressada: +3 s
    expect(tint.since).toBe(4);
    tint.tick(0.2); // chega a 4.3 e começa a próxima
    expect(tint.was).toBe(PALETTES.red);
    expect(tint.to).toBe(PALETTES.blue);
    expect(tint.since).toBe(0);
  });

  it('rejeita paleta desconhecida listando as que existem', () => {
    expect(() => new Tint('green')).toThrow('expected one of blue, red, purple, white');
  });
});

describe('Mood', () => {
  it('aproxima o alvo sem saltar', () => {
    const mood = new Mood(STATES.calm);
    mood.aim(STATES.alert);
    const first = mood.tick(0.1);
    expect(first.energy).toBeGreaterThan(0);
    expect(first.energy).toBeLessThan(0.65);
    let last = first;
    for (let i = 0; i < 200; i++) last = mood.tick(0.1);
    expect(last.energy).toBeCloseTo(0.65, 5);
    expect(last.pace).toBeCloseTo(1.9, 5);
  });
});

describe('stateOf', () => {
  it('devolve o estado e lança com a lista quando não existe', () => {
    expect(stateOf('happy')).toEqual({ palette: 'blue', energy: 0.35, pace: 1.2 });
    expect(() => stateOf('sleepy')).toThrow('expected one of calm, thinking, alert, happy');
  });
});

describe('Touch', () => {
  const view = { width: 100, height: 100, pxPerUnit: 10, yMid: 0 };

  it('sem cursor, a esteira está longe e parada', () => {
    const touch = new Touch();
    touch.tick(0.033);
    const trail = touch.trail();
    expect(trail).toHaveLength(32);
    expect(Array.from(trail.slice(4, 8))).toEqual([0, -100, 0, 0]);
  });

  it('põe o cursor em unidades de mundo, com y para cima, e deixa amostras', () => {
    const touch = new Touch();
    touch.move(50, 50, view);
    touch.move(60, 30, view);
    touch.tick(0.1);
    const trail = touch.trail();
    expect(trail[0]).toBeCloseTo(1);
    expect(trail[1]).toBeCloseTo(2);
    expect(trail[2]).toBeGreaterThan(0);
    expect(trail[4]).toBeCloseTo(1);
    expect(trail[5]).toBeCloseTo(2);
  });

  it('depois de reset, voltar em outro ponto não vira velocidade', () => {
    const touch = new Touch();
    touch.move(10, 50, view);
    touch.tick(0.1);
    touch.tick(1); // parado: a velocidade já se acalmou
    touch.reset();
    touch.move(90, 50, view);
    touch.tick(0.033);
    const trail = touch.trail();
    expect(trail[0]).toBeCloseTo(4);
    expect(trail[2]).toBeCloseTo(0);
    expect(trail[3]).toBeCloseTo(0);
  });
});

describe('Glow', () => {
  it('acende rápido rumo ao alvo e apaga devagar', () => {
    const glow = new Glow();
    glow.aim = 0.7;
    const up = glow.tick(0.05);
    expect(up).toBeGreaterThan(0.35);
    for (let i = 0; i < 20; i++) glow.tick(0.05);
    expect(glow.tick(0.05)).toBeCloseTo(0.7);
    glow.aim = 0;
    const down = glow.tick(0.05);
    expect(down).toBeGreaterThan(0.55);
    for (let i = 0; i < 60; i++) glow.tick(0.05);
    expect(glow.tick(0.05)).toBeCloseTo(0);
  });
});
