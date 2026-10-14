export type Rgb = readonly [number, number, number];

export interface Palette {
  hot: Rgb;
  mid: Rgb;
  cool: Rgb;
}

export const PALETTES = {
  blue: { hot: [0.86, 0.98, 1.0], mid: [0.1, 0.72, 1.0], cool: [0.08, 0.36, 0.95] },
  red: { hot: [1.0, 0.86, 0.72], mid: [1.0, 0.28, 0.18], cool: [0.55, 0.04, 0.08] },
  purple: { hot: [1.0, 0.86, 1.0], mid: [0.88, 0.3, 1.0], cool: [0.4, 0.08, 0.75] },
  white: { hot: [1.0, 1.0, 1.0], mid: [0.72, 0.9, 1.0], cool: [0.35, 0.55, 0.85] },
} as const satisfies Record<string, Palette>;

export type PaletteName = keyof typeof PALETTES;

export function paletteOf(name: string): Palette {
  if (!Object.hasOwn(PALETTES, name)) {
    throw new Error(`unknown soul palette "${name}", expected one of ${Object.keys(PALETTES).join(', ')}`);
  }
  return PALETTES[name as PaletteName];
}
