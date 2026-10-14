// Espelho de config/tokens.json do app: o site tem que parecer a ilha de verdade.
export const THEMES = {
  vermelho: '#f5837a',
  azul: '#76c9f9',
  roxo: '#a07df2',
  verde: '#88e7c0',
  branco: '#d6dae3',
} as const;

export type ThemeName = keyof typeof THEMES;
export const DEFAULT_THEME: ThemeName = 'branco';

export const ISLAND = {
  collapsed: { w: 200, h: 34 },
  expanded: { w: 760, h: 420 },
  radius: 22,
} as const;

// SpringAnimation do Qt (spring 3.5, damping 0.3) traduzida a olho para o motion.
export const SPRING = { type: 'spring', stiffness: 260, damping: 24, mass: 1 } as const;

// Moldura da tela (config/tokens.json "frame"); o encaixe vira um arco simples no site.
export const FRAME = { thickness: 10, radius: 25, fillet: 14, islandRadius: 20 } as const;
