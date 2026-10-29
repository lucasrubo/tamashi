import type { Lang } from './i18n';

// Manifesto dos takes gravados (site/media-src/takes.json gera os arquivos).
// ready=false → a página mostra a animação recriada no lugar do vídeo.
// perLang: o take tem uma versão por língua (o hero, com textos na tela): em inglês, `<id>-en`.
export const MEDIA = {
  // O hero é o filme de site/videos (Remotion), não mais a montagem de media-src: rodar montage.ts sobrescreve.
  hero:         { ready: true, perLang: true, alt: { pt: 'A Tama apresenta a ilha do Tamashi: pesquisa, apps, controles, o Claude pedindo permissão, temas de cor e um painel enviado para a borda da tela', en: 'Tama introduces the Tamashi island: search, apps, controls, Claude asking for permission, color themes and a panel sent to the edge of the screen' } },
  pesquisa:     { ready: true, alt: { pt: 'Pesquisa da ilha filtrando enquanto se digita, com clique direito para executar como administrador', en: 'Island search filtering as you type, with a right-click to run as administrator' } },
  apps:         { ready: true, alt: { pt: 'Arrastando a Calculadora para outra posição entre os apps da ilha', en: 'Dragging Calculator to another spot among the island apps' } },
  jumplist:     { ready: true, alt: { pt: 'Clique direito num app abre o menu com as ações da janela', en: 'Right-clicking an app opens the menu with the window actions' } },
  controles:    { ready: true, alt: { pt: 'Controles na ilha: volume, brilho e troca da saída de som', en: 'Controls on the island: volume, brightness and switching the sound output' } },
  midia:        { ready: true, alt: { pt: 'Cartão de mídia pausando e voltando a tocar a música', en: 'Media card pausing and resuming the music' } },
  som:          { ready: true, alt: { pt: 'Linha ondulando com o som acima da hora na ilha recolhida', en: 'A line rippling with the sound above the clock on the collapsed island' } },
  bandeja:      { ready: true, alt: { pt: 'Bandeja com os ícones do sistema dentro da ilha', en: 'Tray with the system icons inside the island' } },
  notificacoes: { ready: true, alt: { pt: 'Notificações do Windows acendendo a borda da ilha e listadas no sino', en: 'Windows notifications lighting up the edge of the island and listed under the bell' } },
  config:       { ready: true, alt: { pt: 'Config com seções, moldura ajustável e troca da cor de destaque', en: 'Settings with sections, an adjustable frame and switching the accent color' } },
  minimizar:    { ready: true, alt: { pt: 'Minimizando a Calculadora: ela vai para a ilha e volta com um clique', en: 'Minimizing Calculator: it goes to the island and comes back with one click' } },
  atencao:      { ready: true, alt: { pt: 'App pedindo atenção acende a ilha e o ícone dele em vermelho', en: 'An app asking for attention lights up the island and its icon in red' } },
  energia:      { ready: true, alt: { pt: 'Botão de energia com bloquear, suspender, sair, reiniciar e desligar', en: 'Power button with lock, sleep, sign out, restart and shut down' } },
  calendario:   { ready: true, alt: { pt: 'Clique na hora abre o calendário', en: 'Clicking the clock opens the calendar' } },
  'atalho-win':          { ready: true, alt: { pt: 'Tecla Windows abre e fecha a ilha', en: 'The Windows key opens and closes the island' } },
  'atalho-digitar':      { ready: true, alt: { pt: 'Win e digitar leva direto para a Pesquisa', en: 'Win and typing goes straight to Search' } },
  'atalho-wink':         { ready: true, alt: { pt: 'Win+K abre e fecha a ilha na Pesquisa', en: 'Win+K opens and closes the island on Search' } },
  'atalho-wintab':       { ready: true, alt: { pt: 'Win+Tab percorre as janelas na ilha e abre a Calculadora', en: 'Win+Tab steps through the windows on the island and opens Calculator' } },
  'atalho-alttab':       { ready: true, alt: { pt: 'Alt+Tab pela ilha percorre as janelas e abre a Calculadora', en: 'Alt+Tab through the island steps through the windows and opens Calculator' } },
  'atalho-ctrlaltspace': { ready: true, alt: { pt: 'Ctrl+Alt+Espaço mostra e esconde a ilha', en: 'Ctrl+Alt+Space shows and hides the island' } },
  'atalho-alt':          { ready: true, alt: { pt: 'Segurar Alt com o mouse na ilha faz ela sair da frente', en: 'Holding Alt with the mouse on the island makes it move out of the way' } },
};

export type TakeId = keyof typeof MEDIA;

export function mediaFor(id: TakeId, lang: Lang = 'pt') {
  const m: { ready: boolean; perLang?: boolean; alt: Record<Lang, string> } = MEDIA[id];
  if (!m.ready) return null;
  const file = m.perLang && lang !== 'pt' ? `${id}-${lang}` : id;
  return { webm: `/media/${file}.webm`, mp4: `/media/${file}.mp4`, poster: `/media/${file}.jpg`, alt: m.alt[lang] };
}
