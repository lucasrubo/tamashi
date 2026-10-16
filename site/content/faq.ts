export type Pergunta = { q: string; a: string };

// Perguntas da home; também viram FAQPage no JSON-LD e entram no llms.txt.
export const FAQ: Pergunta[] = [
  { q: 'O que é o Tamashi?', a: 'Um app que troca a barra de tarefas do Windows por uma ilha no topo da tela. Ela abre com o mouse ou com a tecla Windows e reúne apps, pesquisa, controles, mídia, notificações e a bandeja.' },
  { q: 'Em qual Windows funciona?', a: 'Ele é feito e testado no Windows 11.' },
  { q: 'Como entro no beta?', a: 'O beta é fechado. Deixe seu e-mail na lista de espera e a gente te chama quando abrir vaga.' },
  { q: 'Ele some com a barra de tarefas do Windows?', a: 'Se você quiser: esconder a barra é opcional na Config. Ao fechar ou desinstalar o Tamashi, a barra do Windows volta. Se algo der errado, Ctrl+Alt+Shift+T fecha o Tamashi na hora.' },
  { q: 'A tecla Windows ainda abre o menu Iniciar?', a: 'Por padrão ela abre a ilha, mas dá para voltar ao menu Iniciar na Config. Combinações como Win+E e Win+Shift+S continuam do Windows.' },
  { q: 'Atrapalha jogos e vídeos em tela cheia?', a: 'Não. Em tela cheia a moldura e a ilha somem daquele monitor e os atalhos ficam suspensos.' },
  { q: 'Funciona com vários monitores?', a: 'Sim, a moldura e a ilha aparecem em todos os monitores.' },
  { q: 'Como ele se atualiza?', a: 'Sozinho: o Tamashi procura versões novas, avisa na ilha e atualiza com um clique.' },
  { q: 'O Tamashi coleta meus dados?', a: 'Só relatórios de erro anônimos, sem teclas, notificações nem arquivos seus, e dá para desligar em Config › Sistema. Os detalhes estão na página de privacidade.' },
];
