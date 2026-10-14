// Manifesto dos takes gravados (site/media-src/takes.json gera os arquivos).
// ready=false → a página mostra a animação recriada no lugar do vídeo.
export const MEDIA = {
  hero:      { ready: false, alt: 'Mouse passa no topo da tela e a ilha do Tamashi se abre' },
  pesquisa:  { ready: false, alt: 'Tecla Windows, digitar "spotify" e abrir pela Pesquisa' },
  apps:      { ready: false, alt: 'Arrastando ícones para reordenar e fixar apps' },
  jumplist:  { ready: false, alt: 'Clique direito num app mostra arquivos recentes e tarefas' },
  controles: { ready: false, alt: 'Trocando a saída de som, Bluetooth e redes Wi-Fi' },
  midia:     { ready: false, alt: 'Cartão de mídia com a música tocando' },
  bandeja:   { ready: false, alt: 'Bandeja de ícones e troca de idioma do teclado' },
  config:    { ready: false, alt: 'Trocando o tema de cor e a transparência' },
  wintab:    { ready: false, alt: 'Win+Tab alterna entre janelas pela ilha' },
  alt:       { ready: false, alt: 'Segurar Alt faz a ilha sair da frente' },
};

export type TakeId = keyof typeof MEDIA;

export function mediaFor(id: TakeId) {
  const m = MEDIA[id];
  if (!m.ready) return null;
  return { webm: `/media/${id}.webm`, mp4: `/media/${id}.mp4`, poster: `/media/${id}.jpg`, alt: m.alt };
}
