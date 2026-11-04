import { localized } from '@/lib/i18n';

export type Pergunta = { q: string; a: string };

// Perguntas da home; também viram FAQPage no JSON-LD e entram no llms.txt.
export const FAQ = localized<Pergunta[]>({
  pt: [
    { q: 'O que é o Tamashi?', a: 'Um app que troca a barra de tarefas do Windows por uma ilha no topo da tela. Ela abre com o mouse ou com a tecla Windows e reúne apps, pesquisa, controles, mídia, notificações e a bandeja.' },
    { q: 'Em qual Windows funciona?', a: 'Ele é feito e testado no Windows 11.' },
    { q: 'Como entro no beta?', a: 'Comprando a licença vitalícia (US$ 5,99, pagamento único) você entra na hora. Se preferir esperar, deixe seu e-mail na lista de espera e a gente te chama quando abrir vaga.' },
    { q: 'Ele some com a barra de tarefas do Windows?', a: 'Se você quiser: esconder a barra é opcional na Config. Ao fechar ou desinstalar o Tamashi, a barra do Windows volta. Se algo der errado, Ctrl+Alt+Shift+T fecha o Tamashi na hora.' },
    { q: 'A tecla Windows ainda abre o menu Iniciar?', a: 'Por padrão ela abre a ilha, mas dá para voltar ao menu Iniciar na Config. Combinações como Win+E e Win+Shift+S continuam do Windows.' },
    { q: 'Atrapalha jogos e vídeos em tela cheia?', a: 'Não. Em tela cheia a moldura e a ilha somem daquele monitor e os atalhos ficam suspensos.' },
    { q: 'Funciona com vários monitores?', a: 'Sim, a moldura e a ilha aparecem em todos os monitores.' },
    { q: 'Como ele se atualiza?', a: 'Sozinho: o Tamashi procura versões novas, avisa na ilha e atualiza com um clique.' },
    { q: 'O Tamashi coleta meus dados?', a: 'Só relatórios de erro anônimos, sem teclas, notificações nem arquivos seus, e dá para desligar em Config › Sistema. Os detalhes estão na página de privacidade.' },
  ],
  en: [
    { q: 'What is Tamashi?', a: 'An app that swaps the Windows taskbar for an island at the top of the screen. It opens with the mouse or the Windows key and brings together apps, search, controls, media, notifications and the tray.' },
    { q: 'Which Windows does it run on?', a: 'It’s built and tested on Windows 11.' },
    { q: 'How do I get into the beta?', a: 'Buy the lifetime license ($5.99, one-time payment) and you’re in right away. If you’d rather wait, leave your email on the waitlist and we’ll invite you when a spot opens up.' },
    { q: 'Does it get rid of the Windows taskbar?', a: 'If you want: hiding the taskbar is optional in Settings. When you close or uninstall Tamashi, the Windows taskbar comes back. If anything goes wrong, Ctrl+Alt+Shift+T closes Tamashi right away.' },
    { q: 'Does the Windows key still open the Start menu?', a: 'By default it opens the island, but you can switch back to the Start menu in Settings. Combos like Win+E and Win+Shift+S still belong to Windows.' },
    { q: 'Does it get in the way of full-screen games and videos?', a: 'No. In full screen the frame and the island disappear from that monitor and the shortcuts are paused.' },
    { q: 'Does it work with multiple monitors?', a: 'Yes, the frame and the island show up on every monitor.' },
    { q: 'How does it update?', a: 'By itself: Tamashi checks for new versions, lets you know on the island and updates in one click.' },
    { q: 'Does Tamashi collect my data?', a: 'Only anonymous error reports, with no keystrokes, notifications or files of yours, and you can turn them off in Settings › System. The details are on the privacy page.' },
  ],
});
