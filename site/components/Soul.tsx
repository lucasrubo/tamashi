'use client';
import Image from 'next/image';
import { useEffect, useRef, useState } from 'react';
import { useReducedMotionSafe } from '@/lib/useReducedMotionSafe';
import { ASSEMBLY_END, FRAME } from '@/lib/soul/constants';
import { FRAGMENT_SHADER, VERTEX_SHADER } from '@/lib/soul/shaders';
import { stateOf, type StateName } from '@/lib/soul/states';
import { buildAvatarSwarm, densityOf } from '@/lib/soul/swarm';
import { Glow, Mood, Tint } from '@/lib/soul/tint';
import { Touch, type View } from '@/lib/soul/touch';

const FLARE_FADE = 1.4; // s para um flare apagar
const HOVER_GLOW = 0.7; // brilho extra com o cursor em cima (interactive)
// O cursor não mexe nas partículas: a esteira fica sempre longe e parada.
const STILL_TRAIL = new Touch().trail();
const CYCLE_EVERY = 4; // s em cada estado de `cycle`
const FRAME_MS = 1000 / 30;
const MAX_DPR = 2;
const STRIDE = 12 * 4; // aRand, aMeta, aFly
const ATTRIBUTES = [['aRand', 0], ['aMeta', 16], ['aFly', 32]] as const;
const UNIFORMS = [
  'uTime', 'uFire', 'uFlare', 'uLevel', 'uShift', 'uYMid', 'uPx', 'uDensity', 'uView',
  'uHot', 'uMid', 'uCool', 'uHotWas', 'uMidWas', 'uCoolWas', 'uTrail',
] as const;

interface SoulProps {
  budget: 'tiny' | 'lite';
  state?: StateName;
  /** Estados que a alma percorre, um a cada 4 s; manda sobre `state`. */
  cycle?: readonly StateName[];
  /** Com o cursor em cima, a alma brilha mais (e assenta devagar ao sair). */
  interactive?: boolean;
  className?: string;
  label: string;
}

interface Gpu {
  gl: WebGL2RenderingContext;
  program: WebGLProgram;
  vao: WebGLVertexArrayObject;
  buffer: WebGLBuffer;
  count: number;
  at: Record<(typeof UNIFORMS)[number], WebGLUniformLocation | null>;
}

function compile(gl: WebGL2RenderingContext, type: GLenum, source: string): WebGLShader {
  const shader = gl.createShader(type)!;
  gl.shaderSource(shader, source);
  gl.compileShader(shader);
  if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS)) throw new Error(`Soul: shader: ${gl.getShaderInfoLog(shader)}`);
  return shader;
}

function createGpu(canvas: HTMLCanvasElement, budget: SoulProps['budget']): Gpu | null {
  const gl = canvas.getContext('webgl2', {
    alpha: true, premultipliedAlpha: true, antialias: false, depth: false, stencil: false, powerPreference: 'low-power',
  });
  if (!gl) return null;
  const program = gl.createProgram();
  const vao = gl.createVertexArray();
  const buffer = gl.createBuffer();
  try {
    const vs = compile(gl, gl.VERTEX_SHADER, VERTEX_SHADER);
    const fs = compile(gl, gl.FRAGMENT_SHADER, FRAGMENT_SHADER);
    gl.attachShader(program, vs);
    gl.attachShader(program, fs);
    gl.linkProgram(program);
    gl.deleteShader(vs);
    gl.deleteShader(fs);
    if (!gl.getProgramParameter(program, gl.LINK_STATUS)) throw new Error(`Soul: link: ${gl.getProgramInfoLog(program)}`);
  } catch (err) {
    releaseGpu({ gl, program, vao, buffer });
    gl.getExtension('WEBGL_lose_context')?.loseContext();
    throw err;
  }

  const { data, count } = buildAvatarSwarm(budget);
  gl.bindVertexArray(vao);
  gl.bindBuffer(gl.ARRAY_BUFFER, buffer);
  gl.bufferData(gl.ARRAY_BUFFER, data, gl.STATIC_DRAW);
  for (const [name, offset] of ATTRIBUTES) {
    const loc = gl.getAttribLocation(program, name);
    gl.enableVertexAttribArray(loc);
    gl.vertexAttribPointer(loc, 4, gl.FLOAT, false, STRIDE, offset);
  }
  gl.bindVertexArray(null);

  // A luz soma, e a opacidade também: o fragment já sai pré-multiplicado.
  gl.enable(gl.BLEND);
  gl.blendFunc(gl.ONE, gl.ONE);
  gl.clearColor(0, 0, 0, 0);
  gl.useProgram(program);
  const at = Object.fromEntries(UNIFORMS.map((u) => [u, gl.getUniformLocation(program, u)])) as Gpu['at'];
  return { gl, program, vao, buffer, count, at };
}

// Só os objetos: o contexto fica com o canvas, para um novo efeito (troca de budget, Fast Refresh)
// reaproveitá-lo; o navegador o solta quando o canvas sai da página.
function releaseGpu({ gl, program, vao, buffer }: Pick<Gpu, 'gl' | 'program' | 'vao' | 'buffer'>) {
  gl.deleteBuffer(buffer);
  gl.deleteVertexArray(vao);
  gl.deleteProgram(program);
}

/** A alma ao vivo (WebGL2, 30 fps, só enquanto se vê); sem WebGL2 ou com movimento reduzido, a imagem parada. */
export function Soul({ budget, state = 'calm', cycle, interactive = false, className, label }: SoulProps) {
  const reduced = useReducedMotionSafe();
  const [failed, setFailed] = useState(false);
  const canvasRef = useRef<HTMLCanvasElement>(null);
  const wanted = useRef({ state, cycle });
  const flareRef = useRef(() => {});
  const glowRef = useRef<(on: boolean) => void>(() => {});

  useEffect(() => {
    wanted.current = { state, cycle };
  }, [state, cycle]);

  useEffect(() => {
    const canvas = canvasRef.current;
    if (reduced || !canvas) return;

    const first = wanted.current.cycle?.[0] ?? wanted.current.state;
    let shown = first;
    const tint = new Tint(stateOf(first).palette);
    const mood = new Mood(stateOf(first));
    const glow = new Glow();
    const view: View = { width: 1, height: 1, pxPerUnit: 1, yMid: (FRAME.top + FRAME.bottom) / 2 };
    let now = 0, fire = ASSEMBLY_END, flare = 0, level = 0, cycleClock = 0;
    let dpr = 1;

    let gpu: Gpu | null = null;
    let raf = 0, last = -1, onScreen = false, lost = false;

    flareRef.current = () => { flare = 1; };
    glowRef.current = (on) => { glow.aim = on ? HOVER_GLOW : 0; };

    // O estado que as props pedem agora; uma troca vira cor nova subindo pelo fogo.
    function follow(dt: number) {
      const { state: fixed, cycle: list } = wanted.current;
      cycleClock += dt;
      const next = list?.length ? list[Math.floor(cycleClock / CYCLE_EVERY) % list.length] : fixed;
      if (next === shown) return;
      shown = next;
      tint.pick(stateOf(next).palette);
      mood.aim(stateOf(next));
    }

    function step(dt: number) {
      follow(dt);
      const drive = mood.tick(dt);
      now += dt;
      flare *= Math.exp(-dt / (FLARE_FADE / 3));
      level = Math.min(1, drive.energy + glow.tick(dt));
      fire += dt * drive.pace * (1 + 0.4 * flare + 0.3 * level);
      tint.tick(dt);
    }

    // A alma cabe na caixa o maior que seu quadro deixa (resizeGL do zip).
    function resize(width: number, height: number) {
      view.width = Math.max(width, 1);
      view.height = Math.max(height, 1);
      view.pxPerUnit = Math.min(view.height / (FRAME.top - FRAME.bottom), view.width / FRAME.minWidth);
      dpr = Math.min(MAX_DPR, window.devicePixelRatio || 1);
      canvas!.width = Math.round(view.width * dpr);
      canvas!.height = Math.round(view.height * dpr);
    }

    function draw({ gl, at, vao, count }: Gpu) {
      gl.viewport(0, 0, gl.drawingBufferWidth, gl.drawingBufferHeight);
      const was = tint.was, to = tint.to;
      gl.uniform1f(at.uTime, now);
      gl.uniform1f(at.uFire, fire);
      gl.uniform1f(at.uFlare, flare);
      gl.uniform1f(at.uLevel, level);
      gl.uniform3fv(at.uHot, to.hot);
      gl.uniform3fv(at.uMid, to.mid);
      gl.uniform3fv(at.uCool, to.cool);
      gl.uniform3fv(at.uHotWas, was.hot);
      gl.uniform3fv(at.uMidWas, was.mid);
      gl.uniform3fv(at.uCoolWas, was.cool);
      gl.uniform1f(at.uShift, tint.since);
      gl.uniform1f(at.uYMid, view.yMid);
      gl.uniform2f(at.uView, (2 * view.pxPerUnit) / view.width, (2 * view.pxPerUnit) / view.height);
      gl.uniform1f(at.uPx, view.pxPerUnit * dpr);
      gl.uniform1f(at.uDensity, densityOf(budget));
      gl.uniform4fv(at.uTrail, STILL_TRAIL);
      gl.clear(gl.COLOR_BUFFER_BIT);
      gl.bindVertexArray(vao);
      gl.drawArrays(gl.POINTS, 0, count);
    }

    function frame(t: number) {
      raf = requestAnimationFrame(frame);
      if (last >= 0 && t - last < FRAME_MS - 4) return; // 30 fps, com folga para o jitter do rAF
      const dt = last < 0 ? 0 : Math.min(0.1, (t - last) / 1000); // ao voltar, o fogo não salta
      last = t;
      step(dt);
      draw(gpu!);
    }

    function run() {
      if (lost) return;
      const on = onScreen && !document.hidden;
      if (on && !gpu) {
        try {
          gpu = createGpu(canvas!, budget);
        } catch (err) {
          console.error(err);
        }
        if (!gpu) {
          setFailed(true);
          return;
        }
      }
      if (on && !raf) {
        last = -1;
        raf = requestAnimationFrame(frame);
      } else if (!on && raf) {
        cancelAnimationFrame(raf);
        raf = 0;
      }
    }

    const io = new IntersectionObserver(([entry]) => {
      onScreen = entry.isIntersecting;
      run();
    });
    io.observe(canvas);
    const ro = new ResizeObserver(([entry]) => resize(entry.contentRect.width, entry.contentRect.height));
    ro.observe(canvas);
    // Contexto perdido (driver, aba em segundo plano): para o laço, solta a GPU e fica na imagem.
    function onLost() {
      lost = true;
      cancelAnimationFrame(raf);
      raf = 0;
      if (gpu) releaseGpu(gpu);
      gpu = null;
      setFailed(true);
    }
    canvas.addEventListener('webglcontextlost', onLost);
    document.addEventListener('visibilitychange', run);

    return () => {
      io.disconnect();
      ro.disconnect();
      document.removeEventListener('visibilitychange', run);
      canvas.removeEventListener('webglcontextlost', onLost);
      cancelAnimationFrame(raf);
      if (gpu) releaseGpu(gpu);
      flareRef.current = () => {};
      glowRef.current = () => {};
    };
  }, [budget, reduced]);

  if (reduced || failed) {
    return <Image src="/soul.png" alt={label} width={202} height={480} className={`object-contain ${className ?? ''}`} />;
  }

  return (
    <canvas
      ref={canvasRef} role="img" aria-label={label} className={className}
      onPointerEnter={() => {
        flareRef.current();
        if (interactive) glowRef.current(true);
      }}
      onPointerLeave={interactive ? () => glowRef.current(false) : undefined}
    />
  );
}
