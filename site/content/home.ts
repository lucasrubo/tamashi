import { localized } from '@/lib/i18n';

// Texto da home, separado dos componentes para a tradução achar tudo num lugar só.
// Os mockups ao lado de cada capítulo são decorativos: o que importa dizer está aqui.

export type Momento = { hora: string; tipo: 'trabalhando' | 'permissao' | 'notificacao' | 'musica' | 'pronto'; texto: string; detalhe?: string };
export type EstiloDock = { nome: string; estilo: 'vidro' | 'escura' | 'clara' | 'moldura'; forma: 'pilula' | 'inteira'; borda: 'baixo' | 'esquerda' };

// Os ícones desenhados no mockup da Pesquisa e dos Controles (components/home/FacilDemos).
export type AppIcone = 'code' | 'whatsapp' | 'discord' | 'claude' | 'spotify' | 'remoto';
export type Bloco = { nome: string; icone: 'ethernet' | 'bluetooth' | 'som' | 'aviao' | 'energia' | 'noturna' | 'acessibilidade' | 'legendas'; ligado?: boolean; menu?: boolean; mais?: boolean };

type Ponto = { titulo: string; texto: string };
type Cores = { branco: string; vermelho: string; azul: string; roxo: string; verde: string };

export type HomeTexto = {
  VIVA: { titulo: string; texto: string; pontos: Ponto[]; momentos: Momento[]; permitir: string; negar: string };
  FACIL: {
    titulo: { antes: string; tecla: string; depois: string };
    texto: string;
    busca: string;
    resultados: { nome: string; onde: string; app: AppIcone }[];
    controlesTitulo: string;
    controlesTexto: string;
    controles: { blocos: Bloco[]; mais: string };
    link: string;
  };
  JEITO: {
    titulo: string;
    texto: string;
    emBreve: string;
    docks: EstiloDock[];
    corTitulo: string;
    corTexto: string;
    abas: string[];
    cores: Cores;
    organizarTitulo: string;
    organizarTexto: string;
    widgets: { nome: string; onde: string }[];
  };
  JUNTO: {
    titulo: string;
    texto: string;
    caminho: string[];
    link: string;
    versoesTitulo: string;
    ritmo: (n: number) => string;
    todas: string;
  };
  PRECO: string;
};

export const HOME = localized<HomeTexto>({
  pt: {
    VIVA: {
      titulo: 'A ilha acompanha o seu dia',
      texto: 'Ela mostra o que está acontecendo sem você abrir nada e se recolhe quando não tem nada para dizer.',
      pontos: [
        { titulo: 'O Claude na ilha', texto: 'Veja o que ele está fazendo e responda pedidos de permissão num clique.' },
        { titulo: 'Notificações', texto: 'As do Windows chegam numa linha, e o sino guarda a lista.' },
        { titulo: 'Som na bolha', texto: 'Com música tocando, uma ondinha aparece na bolha ao lado da ilha.' },
      ],
      momentos: [
        { hora: '09:12', tipo: 'trabalhando', texto: 'Editando page.tsx', detalhe: '1m 12s' },
        { hora: '09:14', tipo: 'permissao', texto: 'Rodar npm run build?' },
        { hora: '11:40', tipo: 'notificacao', texto: 'Ana: subi o arquivo da apresentação', detalhe: 'WhatsApp' },
        { hora: '14:05', tipo: 'musica', texto: 'Tocando agora' },
        { hora: '16:30', tipo: 'pronto', texto: 'Pronto', detalhe: '4m 03s' },
      ],
      permitir: 'Permitir',
      negar: 'Negar',
    },
    FACIL: {
      // O título leva a tecla Win desenhada no meio.
      titulo: { antes: 'Aperte', tecla: 'Win', depois: 'e digite' },
      texto: 'Apps, arquivos, janelas abertas e páginas de Configurações numa busca só, usando o índice do Windows.',
      busca: 'Pesquisar apps, fazer uma conta ou buscar na web',
      resultados: [
        { nome: 'Visual Studio Code — page.tsx', onde: 'Aberta · Code', app: 'code' },
        { nome: 'WhatsApp', onde: 'Aberta · WhatsApp', app: 'whatsapp' },
        { nome: '#geral | Tamashi - Discord', onde: 'Aberta · Discord', app: 'discord' },
        { nome: 'Claude', onde: 'Recente · App', app: 'claude' },
        { nome: 'Spotify', onde: 'Recente · App', app: 'spotify' },
        { nome: 'Conexão de Área de Trabalho Remota', onde: 'Recente · App', app: 'remoto' },
      ],
      controlesTitulo: 'Controles na mão',
      controlesTexto: 'Som, brilho, Bluetooth e Wi-Fi sem abrir as Configurações.',
      controles: {
        blocos: [
          { nome: 'Ethernet', icone: 'ethernet', ligado: true, menu: true },
          { nome: 'Bluetooth', icone: 'bluetooth', ligado: true, menu: true },
          { nome: 'Som', icone: 'som', ligado: true, menu: true },
          { nome: 'Modo avião', icone: 'aviao' },
          { nome: 'Economia de energia', icone: 'energia', mais: true },
          { nome: 'Luz noturna', icone: 'noturna', mais: true },
          { nome: 'Acessibilidade', icone: 'acessibilidade', mais: true },
          { nome: 'Legendas ao vivo', icone: 'legendas' },
        ],
        mais: 'Mais em Configurações rápidas',
      },
      link: 'Ver todos os recursos',
    },
    JEITO: {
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
      ],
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
    },
    JUNTO: {
      titulo: 'Você pede, a gente faz',
      texto: 'Quem testa o beta manda ideias e bugs pelo próprio app. O que faz sentido entra na fila e sai numa versão.',
      caminho: ['Você manda o feedback', 'Ele entra no backlog', 'Sai numa versão nova'],
      link: 'Mandar feedback',
      versoesTitulo: 'Últimas versões',
      ritmo: (n) => (n === 1 ? '1 versão nos últimos 30 dias' : `${n} versões nos últimos 30 dias`),
      todas: 'Ver todas as versões',
    },
    PRECO: 'Quando sair do beta, você paga uma vez e o Tamashi é seu. Sem assinatura.',
  },
  en: {
    VIVA: {
      titulo: 'The island keeps up with your day',
      texto: 'It shows what’s going on without you opening anything, and tucks itself away when there’s nothing to say.',
      pontos: [
        { titulo: 'Claude on the island', texto: 'See what it’s doing and answer permission requests in one click.' },
        { titulo: 'Notifications', texto: 'Windows notifications arrive in a single line, and the bell keeps the list.' },
        { titulo: 'Sound in the bubble', texto: 'When music is playing, a little wave shows up in the bubble next to the island.' },
      ],
      momentos: [
        { hora: '09:12', tipo: 'trabalhando', texto: 'Editing page.tsx', detalhe: '1m 12s' },
        { hora: '09:14', tipo: 'permissao', texto: 'Run npm run build?' },
        { hora: '11:40', tipo: 'notificacao', texto: 'Ana: uploaded the presentation file', detalhe: 'WhatsApp' },
        { hora: '14:05', tipo: 'musica', texto: 'Now playing' },
        { hora: '16:30', tipo: 'pronto', texto: 'Done', detalhe: '4m 03s' },
      ],
      permitir: 'Allow',
      negar: 'Deny',
    },
    FACIL: {
      titulo: { antes: 'Press', tecla: 'Win', depois: 'and type' },
      texto: 'Apps, files, open windows and Settings pages in a single search, using the Windows index.',
      busca: 'Search apps, do math or search the web',
      resultados: [
        { nome: 'Visual Studio Code — page.tsx', onde: 'Open · Code', app: 'code' },
        { nome: 'WhatsApp', onde: 'Open · WhatsApp', app: 'whatsapp' },
        { nome: '#general | Tamashi - Discord', onde: 'Open · Discord', app: 'discord' },
        { nome: 'Claude', onde: 'Recent · App', app: 'claude' },
        { nome: 'Spotify', onde: 'Recent · App', app: 'spotify' },
        { nome: 'Remote Desktop Connection', onde: 'Recent · App', app: 'remoto' },
      ],
      controlesTitulo: 'Controls at hand',
      controlesTexto: 'Sound, brightness, Bluetooth and Wi-Fi without opening Settings.',
      controles: {
        blocos: [
          { nome: 'Ethernet', icone: 'ethernet', ligado: true, menu: true },
          { nome: 'Bluetooth', icone: 'bluetooth', ligado: true, menu: true },
          { nome: 'Sound', icone: 'som', ligado: true, menu: true },
          { nome: 'Airplane mode', icone: 'aviao' },
          { nome: 'Energy saver', icone: 'energia', mais: true },
          { nome: 'Night light', icone: 'noturna', mais: true },
          { nome: 'Accessibility', icone: 'acessibilidade', mais: true },
          { nome: 'Live captions', icone: 'legendas' },
        ],
        mais: 'More in Quick Settings',
      },
      link: 'See all features',
    },
    JEITO: {
      titulo: 'Your dock, your look',
      texto: 'Pick the style, shape and edge of each dock. A pill the size of your apps, or the whole edge.',
      emBreve: 'Docks arrive in an upcoming version. The images are illustrations.',
      docks: [
        { nome: 'Glass', estilo: 'vidro', forma: 'pilula', borda: 'baixo' },
        { nome: 'Dark', estilo: 'escura', forma: 'pilula', borda: 'baixo' },
        { nome: 'Light, full width', estilo: 'clara', forma: 'inteira', borda: 'baixo' },
        { nome: 'Attached to the frame', estilo: 'moldura', forma: 'pilula', borda: 'baixo' },
        { nome: 'Glass, full width', estilo: 'vidro', forma: 'inteira', borda: 'baixo' },
        { nome: 'Dark, on the side', estilo: 'escura', forma: 'pilula', borda: 'esquerda' },
      ],
      corTitulo: 'Your color',
      corTexto: 'The same accent color as the app. Pick one and watch this page change.',
      abas: ['Apps', 'Search', 'Controls', 'Notes'],
      cores: { branco: 'White', vermelho: 'Red', azul: 'Blue', roxo: 'Purple', verde: 'Green' },
      organizarTitulo: 'Every widget where you want it',
      organizarTexto: 'One screen shows everything there is and where it lives. Drag it to the island, a dock or the edge.',
      widgets: [
        { nome: 'Claude', onde: 'Always on the island' },
        { nome: 'Media', onde: 'Windows dock' },
        { nome: 'Calendar', onde: 'Island' },
        { nome: 'Notes', onde: 'Right edge' },
      ],
    },
    JUNTO: {
      titulo: 'You ask, we build it',
      texto: 'Beta testers send ideas and bugs right from the app. What makes sense goes into the queue and ships in a release.',
      caminho: ['You send feedback', 'It goes into the backlog', 'It ships in a new version'],
      link: 'Send feedback',
      versoesTitulo: 'Latest versions',
      ritmo: (n) => (n === 1 ? '1 version in the last 30 days' : `${n} versions in the last 30 days`),
      todas: 'See all versions',
    },
    PRECO: 'When the beta ends, you pay once and Tamashi is yours. No subscription.',
  },
});
