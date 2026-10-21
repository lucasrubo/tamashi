import { useLayoutEffect, useRef } from 'react';
import { FRAME } from '@/lib/soul/constants';
import { FRAGMENT_SHADER, VERTEX_SHADER } from '@/lib/soul/shaders';
import { stateOf, type StateName } from '@/lib/soul/states';
import { buildAvatarSwarm, densityOf } from '@/lib/soul/swarm';
import { Mood, Tint } from '@/lib/soul/tint';
import { Touch } from '@/lib/soul/touch';

// Gêmea por quadro de site/components/Soul.tsx: o mesmo shader e os mesmos uniforms,
// mas sem requestAnimationFrame. Cor e energia são refeitas do zero até `t` a passo
// fixo em todo quadro, então o desenho é função pura do tempo.

const DT = 1 / 60;
const STRIDE = 12 * 4;
const ATTRIBUTES = [['aRand', 0], ['aMeta', 16], ['aFly', 32]] as const;
const UNIFORMS = [
  'uTime', 'uFire', 'uFlare', 'uLevel', 'uShift', 'uYMid', 'uPx', 'uDensity', 'uView',
  'uHot', 'uMid', 'uCool', 'uHotWas', 'uMidWas', 'uCoolWas', 'uTrail',
] as const;
const STILL_TRAIL = new Touch().trail();

type Gpu = { gl: WebGL2RenderingContext; count: number; at: Record<(typeof UNIFORMS)[number], WebGLUniformLocation | null> };

/** Estados no tempo: `[t, nome]`, ordenados. */
export type Moods = readonly (readonly [number, StateName])[];

const CALM: Moods = [[0, 'calm']];

/** A Tama pequena que o app põe no lugar do asterisco do Claude (ClaudeGlyph glyph "tama"), já formada. */
export function TamaGlyph({ t, w, h }: { t: number; w: number; h: number }) {
  return <Tama t={t} fire={8.6 + t} moods={CALM} w={w} h={h} dpr={3} />;
}

function compile(gl: WebGL2RenderingContext, type: GLenum, source: string) {
  const shader = gl.createShader(type)!;
  gl.shaderSource(shader, source);
  gl.compileShader(shader);
  if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS)) throw new Error(`Tama: shader: ${gl.getShaderInfoLog(shader)}`);
  return shader;
}

function createGpu(canvas: HTMLCanvasElement): Gpu {
  // preserveDrawingBuffer: o Remotion tira o print depois do desenho.
  const gl = canvas.getContext('webgl2', { alpha: true, premultipliedAlpha: true, antialias: false, depth: false, stencil: false, preserveDrawingBuffer: true });
  if (!gl) throw new Error('Tama: sem WebGL2 (rode com --gl=angle)');
  const program = gl.createProgram();
  gl.attachShader(program, compile(gl, gl.VERTEX_SHADER, VERTEX_SHADER));
  gl.attachShader(program, compile(gl, gl.FRAGMENT_SHADER, FRAGMENT_SHADER));
  gl.linkProgram(program);
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) throw new Error(`Tama: link: ${gl.getProgramInfoLog(program)}`);
  const { data, count } = buildAvatarSwarm('lite');
  const vao = gl.createVertexArray();
  gl.bindVertexArray(vao);
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
  gl.bufferData(gl.ARRAY_BUFFER, data, gl.STATIC_DRAW);
  for (const [name, offset] of ATTRIBUTES) {
    const loc = gl.getAttribLocation(program, name);
    gl.enableVertexAttribArray(loc);
    gl.vertexAttribPointer(loc, 4, gl.FLOAT, false, STRIDE, offset);
  }
  gl.enable(gl.BLEND);
  gl.blendFunc(gl.ONE, gl.ONE);
  gl.clearColor(0, 0, 0, 0);
  gl.useProgram(program);
  const at = Object.fromEntries(UNIFORMS.map((u) => [u, gl.getUniformLocation(program, u)])) as Gpu['at'];
  return { gl, count, at };
}

/** Cor e energia em `t`, simuladas do zero como o laço do Soul.tsx faria. */
function settle(t: number, moods: Moods) {
  const tint = new Tint(stateOf(moods[0][1]).palette);
  const mood = new Mood(stateOf(moods[0][1]));
  let drive = mood.tick(0);
  let next = 1;
  for (let s = 0; s < t; s += DT) {
    while (next < moods.length && moods[next][0] <= s) {
      tint.pick(stateOf(moods[next][1]).palette);
      mood.aim(stateOf(moods[next][1]));
      next++;
    }
    drive = mood.tick(DT);
    tint.tick(DT);
  }
  return { tint, drive };
}

/**
 * A Tama numa caixa `w` x `h` (px do quadro). `fire` é o relógio do fogo: de 0 a
 * ASSEMBLY_END as partículas voam até formar a alma; depois ela queima.
 */
export function Tama({ t, fire, moods, w, h, flare = 0, level = 0, dpr = 1 }: { t: number; fire: number; moods: Moods; w: number; h: number; flare?: number; level?: number; dpr?: number }) {
  const ref = useRef<HTMLCanvasElement>(null);
  const gpu = useRef<Gpu | null>(null);

  useLayoutEffect(() => {
    const canvas = ref.current!;
    canvas.width = Math.round(w * dpr);
    canvas.height = Math.round(h * dpr);
    gpu.current ??= createGpu(canvas);
    const { gl, at, count } = gpu.current;
    const { tint, drive } = settle(t, moods);
    const pxPerUnit = Math.min(h / (FRAME.top - FRAME.bottom), w / FRAME.minWidth);
    const was = tint.was, to = tint.to;
    gl.viewport(0, 0, gl.drawingBufferWidth, gl.drawingBufferHeight);
    gl.uniform1f(at.uTime, t);
    gl.uniform1f(at.uFire, fire);
    gl.uniform1f(at.uFlare, flare);
    gl.uniform1f(at.uLevel, Math.min(1, drive.energy + level));
    gl.uniform3fv(at.uHot, to.hot);
    gl.uniform3fv(at.uMid, to.mid);
    gl.uniform3fv(at.uCool, to.cool);
    gl.uniform3fv(at.uHotWas, was.hot);
    gl.uniform3fv(at.uMidWas, was.mid);
    gl.uniform3fv(at.uCoolWas, was.cool);
    gl.uniform1f(at.uShift, tint.since);
    gl.uniform1f(at.uYMid, (FRAME.top + FRAME.bottom) / 2);
    gl.uniform2f(at.uView, (2 * pxPerUnit) / w, (2 * pxPerUnit) / h);
    gl.uniform1f(at.uPx, pxPerUnit * dpr);
    gl.uniform1f(at.uDensity, densityOf('lite'));
    gl.uniform4fv(at.uTrail, STILL_TRAIL);
    gl.clear(gl.COLOR_BUFFER_BIT);
    gl.drawArrays(gl.POINTS, 0, count);
  }, [t, fire, moods, w, h, flare, level, dpr]);

  return <canvas ref={ref} style={{ width: w, height: h, display: 'block' }} />;
}
