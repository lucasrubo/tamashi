// Texto da home, separado dos componentes para a tradução achar tudo num lugar só.
// Os mockups ao lado de cada capítulo são decorativos: o que importa dizer está aqui.

export type Momento = { hora: string; tipo: 'trabalhando' | 'permissao' | 'notificacao' | 'musica' | 'pronto'; texto: string; detalhe?: string };

export const VIVA = {
  titulo: 'A ilha acompanha o seu dia',
  texto: 'Ela mostra o que está acontecendo sem você abrir nada e se recolhe quando não tem nada para dizer.',
  pontos: [
    { titulo: 'O Claude na ilha', texto: 'Veja o que ele está fazendo e responda pedidos de permissão num clique.' },
    { titulo: 'Notificações', texto: 'As do Windows chegam numa linha, e o sino guarda a lista.' },
    { titulo: 'Som na pílula', texto: 'Com música tocando, uma linha fininha ondula acima da hora.' },
  ],
  momentos: [
    { hora: '09:12', tipo: 'trabalhando', texto: 'Editando page.tsx', detalhe: '1m 12s' },
    { hora: '09:14', tipo: 'permissao', texto: 'Rodar npm run build?' },
    { hora: '11:40', tipo: 'notificacao', texto: 'Ana: subi o arquivo da apresentação' },
    { hora: '14:05', tipo: 'musica', texto: 'Tocando agora' },
    { hora: '16:30', tipo: 'pronto', texto: 'Pronto', detalhe: '4m 03s' },
  ] satisfies Momento[],
  permitir: 'Permitir',
  negar: 'Negar',
} as const;

export const FACIL = {
  // O título leva a tecla Win desenhada no meio.
  titulo: { antes: 'Aperte', tecla: 'Win', depois: 'e digite' },
  texto: 'Apps, arquivos, janelas abertas e páginas de Configurações numa busca só, usando o índice do Windows.',
  busca: 'vsc',
  resultados: [
    { nome: 'Visual Studio Code', onde: 'App' },
    { nome: 'vscode-atalhos.md', onde: 'Documentos' },
    { nome: 'Pesquisar “vsc” na web', onde: 'Web' },
  ],
  controlesTitulo: 'Controles na mão',
  controlesTexto: 'Som, brilho, Bluetooth e Wi-Fi sem abrir as Configurações.',
  controles: { volume: 'Volume', brilho: 'Brilho', bluetooth: 'Fones WH-1000', wifi: 'Casa 5G' },
  link: 'Ver todos os recursos',
} as const;

export type EstiloDock = { nome: string; estilo: 'vidro' | 'escura' | 'clara' | 'moldura'; forma: 'pilula' | 'inteira'; borda: 'baixo' | 'esquerda' };

export const JEITO = {
  titulo: 'Sua dock, seu visual',
  texto: 'Escolha o estilo, a forma e a borda de cada dock. Pílula do tamanho dos apps ou a borda inteira.',
  emBreve: 'As docks chegam numa próxima versão. As imagens são ilustrações.',
  docks: [
    { nome: 'Vidro', estilo: 'vidro', forma: 'pilula', borda: 'baixo' },
    { nome: 'Escura', estilo: 'escura', forma: 'pilula', borda: 'baixo' },
    { nome: 'Clara, borda inteira', estilo: 'clara', forma: 'inteira', borda: 'baixo' },
    { nome: 'Presa à moldura', estilo: 'moldura', forma: 'pilula', borda: 'baixo' },
    { nome: 'Vidro, borda inteira', estilo: 'vidro', forma: 'inteira', borda: 'baixo' },
    { nome: 'Escura, na lateral', estilo: 'escura', forma: 'pilula', borda: 'esquerda' },
  ] satisfies EstiloDock[],
  corTitulo: 'A cor é sua',
  corTexto: 'A mesma cor de destaque do app. Escolha uma e veja esta página mudar.',
  abas: ['Apps', 'Pesquisa', 'Controles', 'Notas'],
  cores: { branco: 'Branco', vermelho: 'Vermelho', azul: 'Azul', roxo: 'Roxo', verde: 'Verde' },
  organizarTitulo: 'Cada widget onde você quiser',
  organizarTexto: 'Uma tela mostra tudo o que existe e onde mora. Arraste para a ilha, para uma dock ou para a borda.',
  widgets: [
    { nome: 'Claude', onde: 'Sempre na ilha' },
    { nome: 'Mídia', onde: 'Dock Janelas' },
    { nome: 'Calendário', onde: 'Ilha' },
    { nome: 'Notas', onde: 'Borda direita' },
  ],
} as const;

export const JUNTO = {
  titulo: 'Você pede, a gente faz',
  texto: 'Quem testa o beta manda ideias e bugs pelo próprio app. O que faz sentido entra na fila e sai numa versão.',
  caminho: ['Você manda o feedback', 'Ele entra no backlog', 'Sai numa versão nova'],
  link: 'Mandar feedback',
  versoesTitulo: 'Últimas versões',
  ritmo: (n: number) => (n === 1 ? '1 versão nos últimos 30 dias' : `${n} versões nos últimos 30 dias`),
  todas: 'Ver todas as versões',
} as const;

export const PRECO = 'Quando sair do beta, você paga uma vez e o Tamashi é seu. Sem assinatura.';
