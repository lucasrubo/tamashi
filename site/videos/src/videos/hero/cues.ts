import { at, type Grid } from '../../kit/time';

// Mudo: grade fixa de 120 BPM, 1 tempo = 0,5 s, 1 compasso = 2 s. Ver hero-prompt.md.
// Cada recurso tem 2 compassos (4 s): a Tama explica no balão enquanto a ilha mostra.
export const GRID: Grid = { bpm: 120, firstBeat: 0, pickupBeats: 0, beatsPerBar: 4 };
export const b = (bar: number, beat = 1, fraction = 0) => at(GRID, bar, beat, fraction);

export const BARS = 17;
export const DURATION = b(BARS + 1);

export const CUES = {
  // 1: a Tama se forma no centro; a pílula nasce no topo.
  tamaWake: b(1, 1, 0.2),
  tamaFormed: b(1, 4, 0.5),
  pillIn: b(1, 3),
  // 2: frase.
  line1: [b(2, 1), b(2, 1, 0.5), b(2, 2), b(2, 2, 0.5), b(2, 3), b(2, 3, 0.5)],
  line1Out: b(3, 1) - 0.12,
  // 3-4: Pesquisa.
  winKey: b(3, 1, 0.5),
  winPress: b(3, 2, 0.5),
  searchOpen: b(3, 3),
  typed: [b(3, 4), b(3, 4, 0.5), b(4, 1), b(4, 1, 0.5)],
  results: [b(4, 2), b(4, 2, 0.5), b(4, 3)],
  resultPick: b(4, 4),
  // 5-6: Apps. A aba passa da Pesquisa para Apps; um app fixado é arrastado duas casas.
  searchClose: b(5, 1),
  appsGrab: b(5, 3),
  appsDrop: b(6, 1),
  // 7-8: Controles. Liga o Bluetooth; o volume sobe arrastado.
  controlsOpen: b(7, 1),
  tileClick: b(7, 3),
  sliderGrab: b(8, 1),
  sliderDrop: b(8, 2, 0.5),
  controlsClose: b(9, 1) - 0.25,
  // 9: frase do Claude.
  line2: [b(9, 1), b(9, 1, 0.5), b(9, 2, 0.5), b(9, 3)],
  line2Out: b(10, 1) - 0.12,
  // 10-11: Claude ao vivo, permissão, pronto.
  claudeLive: b(10, 1),
  permOpen: b(10, 3),
  permClick: b(11, 1, 0.5),
  claudeDone: b(11, 2),
  // 12-13: temas. Config › Tema e cores, uma cor de destaque por tempo.
  themeOpen: b(12, 1),
  accentPicks: [b(12, 3), b(12, 4), b(13, 1)],
  themeClose: b(14, 1),
  // 14-15: widget. A ilha passa de Config para Notificações; clique direito no sino; o menu
  // "Enviar Notificações para"; um canto; o painel viaja até a borda e fica lá.
  notifOpen: b(14, 1),
  menuOpen: b(14, 3),
  menuHover: b(14, 4),
  sendClick: b(15, 1),
  widgetClose: b(16, 1),
  // 16-17: final. A Tama volta para o lado da frase do hero, tudo se recolhe e volta ao quadro 0.
  tamaRise: b(16, 1),
  line3: [b(16, 1, 0.5), b(16, 2), b(16, 2, 0.5), b(16, 3), b(16, 4), b(16, 4, 0.5), b(17, 1), b(17, 1, 0.5)],
  line3Out: b(17, 3),
  islandOut: b(17, 3),
  tamaDissolve: b(17, 3, 0.2),
  tamaGone: b(17, 4, 0.6),
} as const;

// Ordem das cores de destaque em theme.ts (ACCENTS): branco, vermelho, azul, roxo, verde.
export const ACCENT_PICKS = [1, 3, 2] as const;

/** O que a Tama fala em cada cena, de quando a cena começa até a seguinte. */
export const SPEECH: readonly { from: number; to: number; text: string }[] = [
  { from: b(3, 1), to: b(5, 1), text: 'Aperte Win e digite: apps, contas e a web.' },
  { from: b(5, 1), to: b(7, 1), text: 'Seus apps fixados. Arraste para reordenar.' },
  { from: b(7, 1), to: b(9, 1) - 0.25, text: 'Som, Bluetooth e Wi-Fi sem abrir as Configurações.' },
  { from: b(10, 1), to: b(12, 1), text: 'O Claude pede permissão aqui. Você responde num clique.' },
  { from: b(12, 1), to: b(14, 1), text: 'Personalize do seu jeito!' },
  // A cena inteira: a lista que viaja até o canto passa por trás, desfocada pelo véu da fala.
  { from: b(14, 1), to: b(16, 1), text: 'Clique direito num painel e mande ele para a borda.' },
];
