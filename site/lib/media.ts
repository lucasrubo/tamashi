// Manifesto dos takes gravados (site/media-src/takes.json gera os arquivos).
// ready=false â†’ a pÃ¡gina mostra a animaÃ§Ã£o recriada no lugar do vÃ­deo.
export const MEDIA = {
  hero:      { ready: false, alt: 'A ilha do Tamashi abrindo: apps, pesquisa, controles e troca de cor' },
  pesquisa:  { ready: false, alt: 'Pesquisa da ilha encontrando a Calculadora enquanto se digita' },
  apps:      { ready: false, alt: 'Arrastando uma janela aberta para reordenar os apps na ilha' },
  jumplist:  { ready: false, alt: 'Clique direito num app abre o menu com as aÃ§Ãµes da janela' },
  controles: { ready: false, alt: 'Controles na ilha: rede, saÃ­da de som, volume, brilho e mÃºsica' },
  midia:     { ready: false, alt: 'CartÃ£o de mÃ­dia com a mÃºsica tocando' },
  bandeja:   { ready: false, alt: 'Bandeja com os Ã­cones do sistema dentro da ilha' },
  config:    { ready: false, alt: 'Trocando a cor de destaque da interface na Config' },
  wintab:    { ready: false, alt: 'Win+Tab alterna entre janelas pela ilha' },
  alt:       { ready: false, alt: 'Segurar Alt faz a ilha sair da frente' },
};

export type TakeId = keyof typeof MEDIA;

export function mediaFor(id: TakeId) {
  const m = MEDIA[id];
  if (!m.ready) return null;
  return { webm: `/media/${id}.webm`, mp4: `/media/${id}.mp4`, poster: `/media/${id}.jpg`, alt: m.alt };
}
