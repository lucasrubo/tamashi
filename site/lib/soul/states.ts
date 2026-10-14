import type { PaletteName } from './palettes';

/** O que um projeto diz que a alma está fazendo: cor, o quanto o fogo sobe e a pressa (1 = ritmo da página). */
export interface AvatarState {
  palette: PaletteName;
  energy: number;
  pace: number;
}

export const STATES = {
  calm: { palette: 'white', energy: 0.0, pace: 1.0 },
  thinking: { palette: 'purple', energy: 0.2, pace: 1.5 },
  alert: { palette: 'red', energy: 0.65, pace: 1.9 },
  happy: { palette: 'blue', energy: 0.35, pace: 1.2 },
} as const satisfies Record<string, AvatarState>;

export type StateName = keyof typeof STATES;

export function stateOf(name: string): AvatarState {
  if (!Object.hasOwn(STATES, name)) {
    throw new Error(`unknown avatar state "${name}", expected one of ${Object.keys(STATES).join(', ')}`);
  }
  return STATES[name as StateName];
}
