import { localized } from '@/lib/i18n';

export type Atalho = { keys: string[]; title: string; text: string };
export type Gesto = { title: string; text: string };

export const ATALHOS = localized<Atalho[]>({
  pt: [
    { keys: ['Win'], title: 'Abrir a ilha', text: 'A tecla Windows sozinha abre o Tamashi no lugar do menu Iniciar. Combinações como Win+E e Win+Shift+S continuam do Windows.' },
    { keys: ['Win', 'digitar'], title: 'Pesquisar', text: 'Aperte Win e já comece a digitar: a ilha vai direto para a Pesquisa.' },
    { keys: ['Win', 'K'], title: 'Pesquisa direto', text: 'Abre a ilha na Pesquisa. Apertar de novo fecha.' },
    { keys: ['Win', 'Tab'], title: 'Trocar de janela', text: 'Segure o Win e aperte Tab: a ilha abre nos Apps e cada Tab avança pelas janelas abertas (Shift+Tab volta). As setas também andam pela seleção, e soltar o Win abre a janela escolhida.' },
    { keys: ['Alt', 'Tab'], title: 'Alt+Tab pela ilha', text: 'O Alt+Tab também pode passar pela ilha: segure o Alt, cada Tab avança pelas janelas e soltar abre a escolhida. Dá para voltar ao do Windows em Config › Teclado.' },
    { keys: ['Ctrl', 'Alt', 'Space'], title: 'Mostrar ou esconder', text: 'Abre ou fecha a ilha de qualquer lugar (fora de apps em tela cheia).' },
    { keys: ['Alt'], title: 'Sair da frente', text: 'Segurando Alt com o mouse sobre a ilha, ela se afasta para você clicar no que está embaixo dela.' },
    { keys: ['Ctrl', 'Alt', 'Shift', 'T'], title: 'Pânico', text: 'Fecha o Tamashi na hora e devolve a barra do Windows. Para quando algo der errado.' },
  ],
  en: [
    { keys: ['Win'], title: 'Open the island', text: 'The Windows key on its own opens Tamashi instead of the Start menu. Combos like Win+E and Win+Shift+S still belong to Windows.' },
    { keys: ['Win', 'type'], title: 'Search', text: 'Press Win and just start typing: the island goes straight to Search.' },
    { keys: ['Win', 'K'], title: 'Straight to Search', text: 'Opens the island on Search. Press it again to close.' },
    { keys: ['Win', 'Tab'], title: 'Switch windows', text: 'Hold Win and press Tab: the island opens on Apps and each Tab steps through the open windows (Shift+Tab goes back). The arrow keys move the selection too, and letting go of Win opens the chosen window.' },
    { keys: ['Alt', 'Tab'], title: 'Alt+Tab through the island', text: 'Alt+Tab can go through the island too: hold Alt, each Tab steps through the windows and letting go opens the chosen one. You can switch back to the Windows one in Settings › Keyboard.' },
    { keys: ['Ctrl', 'Alt', 'Space'], title: 'Show or hide', text: 'Opens or closes the island from anywhere (except full-screen apps).' },
    { keys: ['Alt'], title: 'Get out of the way', text: 'Hold Alt with the mouse over the island and it moves aside so you can click whatever is under it.' },
    { keys: ['Ctrl', 'Alt', 'Shift', 'T'], title: 'Panic', text: 'Closes Tamashi right away and gives you back the Windows taskbar. For when something goes wrong.' },
  ],
});

export const GESTOS = localized<Gesto[]>({
  pt: [
    { title: 'Clique direito num app', text: 'Abre a Jump List: arquivos recentes e tarefas do app.' },
    { title: 'Arrastar um ícone', text: 'Reordena apps fixados e janelas abertas.' },
    { title: 'Clicar na hora', text: 'Abre o Calendário.' },
    { title: 'Digitar com a ilha aberta', text: 'Mesmo aberta pelo mouse, digitar leva para a Pesquisa.' },
  ],
  en: [
    { title: 'Right-click an app', text: 'Opens the Jump List: the app’s recent files and tasks.' },
    { title: 'Drag an icon', text: 'Reorders pinned apps and open windows.' },
    { title: 'Click the clock', text: 'Opens the Calendar.' },
    { title: 'Type with the island open', text: 'Even when opened by mouse, typing takes you to Search.' },
  ],
});
