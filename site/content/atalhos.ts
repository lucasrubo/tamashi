import type { IslandScene } from '@/components/IslandDemo';
import type { TakeId } from '@/lib/media';

export type Atalho = { keys: string[]; title: string; text: string; result: IslandScene; take?: TakeId };

export const ATALHOS: Atalho[] = [
  { keys: ['Win'], title: 'Abrir a ilha', text: 'A tecla Windows sozinha abre o Tamashi no lugar do menu Iniciar. Combinações como Win+E e Win+Shift+S continuam do Windows.', result: { expanded: true, tab: 'Apps' }, take: 'atalho-win' },
  { keys: ['Win', 'digitar'], title: 'Pesquisar', text: 'Aperte Win e já comece a digitar: a ilha vai direto para a Pesquisa.', result: { expanded: true, tab: 'Pesquisa' }, take: 'atalho-digitar' },
  { keys: ['Win', 'K'], title: 'Pesquisa direto', text: 'Abre a ilha na Pesquisa. Apertar de novo fecha.', result: { expanded: true, tab: 'Pesquisa' }, take: 'atalho-wink' },
  { keys: ['Win', 'Tab'], title: 'Trocar de janela', text: 'Segure o Win e aperte Tab: a ilha abre nos Apps e cada Tab avança pelas janelas abertas (Shift+Tab volta). As setas também andam pela seleção, e soltar o Win abre a janela escolhida.', result: { expanded: true, tab: 'Apps' }, take: 'atalho-wintab' },
  { keys: ['Alt', 'Tab'], title: 'Alt+Tab pela ilha', text: 'O Alt+Tab também pode passar pela ilha: segure o Alt, cada Tab avança pelas janelas e soltar abre a escolhida. Dá para voltar ao do Windows em Config › Teclado.', result: { expanded: true, tab: 'Apps' }, take: 'atalho-alttab' },
  { keys: ['Ctrl', 'Alt', 'Space'], title: 'Mostrar ou esconder', text: 'Abre ou fecha a ilha de qualquer lugar (fora de apps em tela cheia).', result: { expanded: true, tab: 'Apps' }, take: 'atalho-ctrlaltspace' },
  { keys: ['Alt'], title: 'Sair da frente', text: 'Segurando Alt com o mouse sobre a ilha, ela se afasta para você clicar no que está embaixo dela.', result: { expanded: false }, take: 'atalho-alt' },
  { keys: ['Ctrl', 'Alt', 'Shift', 'T'], title: 'Pânico', text: 'Fecha o Tamashi na hora e devolve a barra do Windows. Para quando algo der errado.', result: { expanded: false } },
];

export const GESTOS = [
  { title: 'Clique direito num app', text: 'Abre a Jump List: arquivos recentes e tarefas do app.' },
  { title: 'Arrastar um ícone', text: 'Reordena apps fixados e janelas abertas.' },
  { title: 'Clicar na hora', text: 'Abre o Calendário.' },
  { title: 'Digitar com a ilha aberta', text: 'Mesmo aberta pelo mouse, digitar leva para a Pesquisa.' },
];
