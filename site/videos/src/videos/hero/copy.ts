import { createContext, useContext } from 'react';

// Os textos do filme nas duas línguas do site. A ilha usa as traduções do app (i18n/tamashi_en.ts).

export type Lang = 'pt' | 'en';

type Line = { words: string[]; accent?: string[] };

export type Copy = {
  /** Frases grandes; `claude` é a do logo: a palavra com o logo e o resto das duas linhas. */
  line1: [Line, Line];
  claude: { before?: string; name: string; after: string; line2: Line };
  line3: [Line, Line];
  /** Uma fala da Tama por cena, na ordem de SPEECH (cues.ts). */
  speech: string[];
  search: { placeholder: string; app: string; appNote: string; web: string };
  live: string;
  perm: { title: string; allow: string; always: string; deny: string };
  done: string;
  notif: { title: string; clear: string; app: string; when: string; text: string; detail: string };
  controls: { home: string; on: string; off: string; sound: string; headphones: string; plane: string };
  config: { section: string; nav: string[]; theme: string; themes: string[]; islandColor: string; accent: string; transparency: string };
  send: { title: string; hover: string; pick: string };
};

export const COPY: Record<Lang, Copy> = {
  pt: {
    line1: [{ words: ['Tudo', 'a', 'um', 'gesto'] }, { words: ['de', 'distância'], accent: ['distância'] }],
    claude: { before: 'O', name: 'Claude', after: 'trabalha.', line2: { words: ['Você', 'acompanha.'], accent: ['acompanha.'] } },
    line3: [{ words: ['A', 'barra', 'do', 'Windows'] }, { words: ['virou', 'uma', 'ilha', 'viva.'], accent: ['ilha', 'viva.'] }],
    speech: [
      'Aperte Win e digite: apps, contas e a web.',
      'Seus apps fixados. Arraste para reordenar.',
      'Som, Bluetooth e Wi-Fi sem abrir as Configurações.',
      'O Claude pede permissão aqui. Você responde num clique.',
      'Personalize do seu jeito!',
      'Clique direito num painel e mande ele para a borda.',
    ],
    search: { placeholder: 'Pesquisar apps, fazer uma conta ou buscar na web', app: 'Calculadora', appNote: 'App', web: 'Pesquisar na web' },
    live: 'Editando Island.qml',
    perm: { title: 'O Claude Code quer executar', allow: 'Permitir', always: 'Sempre permitir', deny: 'Negar' },
    done: 'Pronto',
    notif: { title: 'Notificações', clear: 'Limpar tudo', app: 'Ferramenta de Captura', when: 'agora', text: 'O texto foi copiado para a área de transferência.', detail: 'Salvo automaticamente na pasta de capturas de tela.' },
    controls: { home: 'Casa', on: 'Ligado', off: 'Desligado', sound: 'Som', headphones: 'Fones', plane: 'Modo avião' },
    config: { section: 'Aparência', nav: ['Tema e cores', 'Ilha', 'Moldura', 'Tama'], theme: 'Tema', themes: ['Escuro', 'Claro (beta)', 'Do Windows (beta)'], islandColor: 'Cor da ilha', accent: 'Cor de destaque', transparency: 'Transparência' },
    send: { title: 'Enviar Notificações para', hover: 'Canto inferior direito', pick: 'Escolha um lugar da borda' },
  },
  en: {
    line1: [{ words: ['Everything', 'is'] }, { words: ['one', 'gesture', 'away'], accent: ['away'] }],
    claude: { name: 'Claude', after: 'works.', line2: { words: ['You', 'decide.'], accent: ['decide.'] } },
    line3: [{ words: ['The', 'Windows', 'taskbar,'] }, { words: ['now', 'a', 'living', 'island.'], accent: ['living', 'island.'] }],
    speech: [
      'Press Win and type: apps, math and the web.',
      'Your pinned apps. Drag to reorder.',
      'Sound, Bluetooth and Wi-Fi without opening Settings.',
      'Claude asks for permission here. You answer in one click.',
      'Make it yours!',
      'Right-click a panel and send it to the edge.',
    ],
    search: { placeholder: 'Search apps, do math or search the web', app: 'Calculator', appNote: 'App', web: 'Search the web' },
    live: 'Editing Island.qml',
    perm: { title: 'Claude Code wants to run', allow: 'Allow', always: 'Always allow', deny: 'Deny' },
    done: 'Done',
    notif: { title: 'Notifications', clear: 'Clear all', app: 'Snipping Tool', when: 'now', text: 'Text copied to the clipboard.', detail: 'Automatically saved to the screenshots folder.' },
    controls: { home: 'Home', on: 'On', off: 'Off', sound: 'Sound', headphones: 'Headphones', plane: 'Airplane mode' },
    config: { section: 'Appearance', nav: ['Theme & colors', 'Island', 'Frame', 'Tama'], theme: 'Theme', themes: ['Dark', 'Light (beta)', 'Windows (beta)'], islandColor: 'Island color', accent: 'Accent color', transparency: 'Transparency' },
    send: { title: 'Send Notifications to', hover: 'Bottom right corner', pick: 'Pick a spot on the edge' },
  },
};

export const CopyContext = createContext<Copy>(COPY.pt);
export const useCopy = () => useContext(CopyContext);
