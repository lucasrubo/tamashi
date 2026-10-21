// Manifesto dos takes gravados (site/media-src/takes.json gera os arquivos).
// ready=false → a página mostra a animação recriada no lugar do vídeo.
export const MEDIA = {
  // O hero é o filme de site/videos (Remotion), não mais a montagem de media-src: rodar montage.ts sobrescreve.
  hero:         { ready: true, alt: 'A Tama apresenta a ilha do Tamashi: pesquisa, apps, controles, o Claude pedindo permissão, temas de cor e um painel enviado para a borda da tela' },
  pesquisa:     { ready: true, alt: 'Pesquisa da ilha filtrando enquanto se digita, com clique direito para executar como administrador' },
  apps:         { ready: true, alt: 'Arrastando a Calculadora para outra posição entre os apps da ilha' },
  jumplist:     { ready: true, alt: 'Clique direito num app abre o menu com as ações da janela' },
  controles:    { ready: true, alt: 'Controles na ilha: volume, brilho e troca da saída de som' },
  midia:        { ready: true, alt: 'Cartão de mídia pausando e voltando a tocar a música' },
  som:          { ready: true, alt: 'Linha ondulando com o som acima da hora na ilha recolhida' },
  bandeja:      { ready: true, alt: 'Bandeja com os ícones do sistema dentro da ilha' },
  notificacoes: { ready: true, alt: 'Notificações do Windows acendendo a borda da ilha e listadas no sino' },
  config:       { ready: true, alt: 'Config com seções, moldura ajustável e troca da cor de destaque' },
  minimizar:    { ready: true, alt: 'Minimizando a Calculadora: ela vai para a ilha e volta com um clique' },
  atencao:      { ready: true, alt: 'App pedindo atenção acende a ilha e o ícone dele em vermelho' },
  energia:      { ready: true, alt: 'Botão de energia com bloquear, suspender, sair, reiniciar e desligar' },
  calendario:   { ready: true, alt: 'Clique na hora abre o calendário' },
  'atalho-win':          { ready: true, alt: 'Tecla Windows abre e fecha a ilha' },
  'atalho-digitar':      { ready: true, alt: 'Win e digitar leva direto para a Pesquisa' },
  'atalho-wink':         { ready: true, alt: 'Win+K abre e fecha a ilha na Pesquisa' },
  'atalho-wintab':       { ready: true, alt: 'Win+Tab percorre as janelas na ilha e abre a Calculadora' },
  'atalho-alttab':       { ready: true, alt: 'Alt+Tab pela ilha percorre as janelas e abre a Calculadora' },
  'atalho-ctrlaltspace': { ready: true, alt: 'Ctrl+Alt+Espaço mostra e esconde a ilha' },
  'atalho-alt':          { ready: true, alt: 'Segurar Alt com o mouse na ilha faz ela sair da frente' },
};

export type TakeId = keyof typeof MEDIA;

export function mediaFor(id: TakeId) {
  const m = MEDIA[id];
  if (!m.ready) return null;
  return { webm: `/media/${id}.webm`, mp4: `/media/${id}.mp4`, poster: `/media/${id}.jpg`, alt: m.alt };
}
