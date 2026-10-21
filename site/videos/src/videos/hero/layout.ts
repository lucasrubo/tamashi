import { createContext, useContext } from 'react';
import type { Rect } from '../../kit/move';

// Onde cada coisa fica no quadro. As cenas e os tempos (cues.ts) são os mesmos nas duas
// versões; só muda o layout: 16:9 para o site no computador, 4:5 para o celular.

export type Point = { x: number; y: number };

export type Layout = {
  W: number;
  H: number;
  /** Escala da ilha (1x = px do app). */
  zoom: number;
  tama: { center: Rect; side: Rect; guide: Rect };
  /** A fala da Tama nas cenas: ponto de partida, tamanho da letra e largura máxima. */
  speech: Point & { size: number; maxWidth: number };
  /** Frases grandes: altura do centro, tamanho, e o quanto andam para o lado quando a Tama está ao lado. */
  punch: { y: number; size: number; finalSize: number; besideX: number };
  winKey: Point;
  /** Onde o cursor descansa entre as ações (fora do caminho das falas e da ilha). */
  rest: { apps: Point; afterControls: Point; perm: Point; theme: Point; notif: Point; afterWidget: Point };
};

export const LANDSCAPE: Layout = {
  W: 1920, H: 1080, zoom: 1.6,
  tama: {
    center: { x: 810, y: 250, w: 300, h: 590 },
    side: { x: 250, y: 290, w: 260, h: 510 },
    // Embaixo da onda de luz, onde o fundo é escuro e a fala lê bem.
    guide: { x: 90, y: 650, w: 190, h: 373 },
  },
  speech: { x: 340, y: 850, size: 34, maxWidth: 660 },
  punch: { y: 545, size: 128, finalSize: 118, besideX: 260 },
  winKey: { x: 890, y: 470 },
  rest: {
    apps: { x: 1250, y: 520 },
    afterControls: { x: 1400, y: 700 },
    perm: { x: 1500, y: 980 },
    theme: { x: 1450, y: 560 },
    notif: { x: 1360, y: 620 },
    afterWidget: { x: 1320, y: 560 },
  },
};

// Celular, em 4:5 (o 9:16 deixava o terço de baixo vazio): a ilha no topo na largura da tela;
// a Tama e a fala, maiores, no meio; o painel do widget vai para o canto de baixo. As frases
// empilham sob a Tama.
export const PORTRAIT: Layout = {
  W: 1080, H: 1350, zoom: 1.4,
  tama: {
    center: { x: 390, y: 360, w: 300, h: 590 },
    side: { x: 440, y: 230, w: 200, h: 393 },
    guide: { x: 60, y: 610, w: 200, h: 393 },
  },
  speech: { x: 290, y: 790, size: 50, maxWidth: 720 },
  punch: { y: 840, size: 84, finalSize: 76, besideX: 0 },
  winKey: { x: 470, y: 470 },
  rest: {
    apps: { x: 760, y: 560 },
    afterControls: { x: 820, y: 600 },
    perm: { x: 820, y: 640 },
    theme: { x: 820, y: 560 },
    notif: { x: 760, y: 600 },
    afterWidget: { x: 700, y: 640 },
  },
};

export const LayoutContext = createContext<Layout>(LANDSCAPE);
export const useLayout = () => useContext(LayoutContext);

/** A faixa da moldura (e o topo da ilha), em px do quadro. */
export const bandOf = (L: Layout) => 14 * L.zoom;
