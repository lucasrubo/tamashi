import { Composition } from 'remotion';
import { Hero, type Format } from './videos/hero/Hero';
import { DURATION } from './videos/hero/cues';

type Props = { fps: number; format: Format; debug?: boolean };

// O mesmo filme em dois layouts (videos/hero/layout.ts): 16:9 para o site no computador,
// 4:5 para o celular, onde o 16:9 encolhe demais para ler.
const FORMATS = [
  { id: 'Hero', format: 'landscape', width: 1920, height: 1080 },
  { id: 'HeroVertical', format: 'portrait', width: 1080, height: 1350 },
] as const;

export function Root() {
  return (
    <>
      {FORMATS.map((f) => (
        <Composition
          key={f.id}
          id={f.id}
          component={Hero}
          width={f.width}
          height={f.height}
          fps={60}
          durationInFrames={Math.round(DURATION * 60)}
          defaultProps={{ fps: 60, format: f.format } as Props}
          calculateMetadata={({ props }) => {
            const { fps } = props as Props;
            return { fps, durationInFrames: Math.round(DURATION * fps) };
          }}
        />
      ))}
    </>
  );
}
