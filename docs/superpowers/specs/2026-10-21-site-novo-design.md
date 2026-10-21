# Home nova do site: a ilha contada em capítulos

Data: 2026-10-21 · Status: aprovado e implementado · Backlog #5

Referência de ritmo: https://lumabar.xyz/#overview. Não copiamos o visual: a home continua no sistema
do site (fundo `bg`, Geist, cor de destaque por `data-theme`, raios da ilha). O que vem da lumabar é a
**estrutura**: uma frase curta por seção, uma demonstração que mostra em vez de listar, e o preço como
fecho.

## Por quê

Hoje, depois do filme, a home vira uma grade de 6 cards iguais. Cada card é um quadro do filme que a
pessoa acabou de ver, então a grade repete o hero e não diz por que o Tamashi é diferente. A home nova
troca a grade por quatro capítulos, cada um com uma ideia só.

## Ordem da página

```
[ Hero: filme (sem mudança) + BetaBadge ]

1. Viva            texto à esquerda | o dia da ilha (linha do tempo de pílulas) à direita
2. Fácil           Win + digitar → pesquisa | controles na mão
3. Do seu jeito    "Sua dock, seu visual": 6 estilos lado a lado
                   + cor de destaque (troca a cor da página de verdade)
                   + organizar widgets
4. Feito junto     feedback que vira recurso + últimas versões (dados reais)

[ A Tama vai te guiar (sem mudança) ]
[ FAQ (sem mudança) ]
[ Lista do beta + aviso "pagou uma vez, é seu" ]
```

Alinhamento: títulos e texto sempre à esquerda; só a lista do beta, no fim, fica centralizada como hoje.
Nada de rótulo em caixa alta acima dos títulos nem numeração 01/02 (os capítulos não são uma sequência).

## Capítulos

### 1. Viva — "A ilha acompanha o seu dia"
Uma coluna vertical de pílulas da ilha, cada uma com a hora ao lado, como um dia passando
(isto sim é uma sequência no tempo, então a hora é a marcação):

- 09:12 · Claude trabalhando: ícone girando, "Editando page.tsx", 1m 12s
- 09:14 · Claude pede permissão: card com Permitir / Negar
- 11:40 · Notificação: "Ana: subi o arquivo" com a Tama na bolha ao lado
- 14:05 · Música: a linha que ondula com o som
- 16:30 · Claude pronto: pílula verde, 4m 03s

Texto: o Claude na ilha (ver o que ele faz e responder num clique), notificações do Windows na ilha,
som na pílula. Uma única animação na página inteira mora aqui: as pílulas entram uma a uma quando a
seção aparece (respeita `prefers-reduced-motion`: aparecem todas de uma vez).

### 2. Fácil — "Aperte Win e digite"
Duas metades:
- **Pesquisa:** teclas `Win` (estilo `kbd` do site) e uma ilha aberta na Pesquisa com "vsc" digitado e
  resultados (app, arquivo, configuração do Windows).
- **Controles na mão:** um recorte da aba Controles com volume, brilho, Bluetooth e Wi-Fi.
Link "Ver todos os recursos" para `/recursos`.

### 3. Do seu jeito — "Sua dock, seu visual" (o momento marcante da página)
- **Docks lado a lado:** uma grade de 6 miniaturas de área de trabalho, cada uma com uma dock de estilo
  diferente, nos estilos e formas do spec das docks (`2026-10-21-docks-design.md`): Vidro, Escura,
  Clara na borda inteira, Presa à moldura, Vidro na borda inteira e Escura na lateral. Cada miniatura é HTML/CSS
  (papel de parede em gradiente suave + dock + ícones como quadradinhos), com o nome do estilo embaixo.
  Pequena nota: "Docks chegam numa próxima versão" (é ilustração, não print).
- **Cor de destaque:** as 5 cores do app como bolinhas; clicar troca o `data-theme` da página, então o
  site inteiro (inclusive as docks) muda de cor. É o mesmo ajuste que existe no app.
- **Organizar widgets:** como no spec da tela: mini mapa da tela (ilha, dock, borda) em cima e a
  lista de widgets embaixo, com a Notas no meio do arraste para a borda direita.

### 4. Feito junto — "Você pede, a gente faz"
- Esquerda: o caminho de um pedido: Feedback enviado → Entrou no backlog → Saiu na versão.
  Link para `/feedback`.
- Direita: as 3 últimas versões de `fetchReleases()` (versão, data, primeira nota) e uma frase de
  ritmo calculada dos dados: "N versões nos últimos 30 dias". Sem dado (Supabase fora), a coluna some.

### Lista do beta + preço
Mantém o `MagicLinkForm`. Acima dele, um aviso discreto, não uma tabela de preço:
"Quando sair do beta, você paga uma vez e o Tamashi é seu. Sem assinatura."

## Conteúdo e i18n

Todo texto novo fica em `site/content/home.ts` (objeto tipado, mesmo estilo de `recursos.ts`), para a
sessão de i18n traduzir sem caçar string em componente. Os componentes só recebem o texto.

## Componentes

- `components/home/DiaDaIlha.tsx` (client, a animação de entrada)
- `components/home/PesquisaDemo.tsx`, `ControlesDemo.tsx` (server, estáticos)
- `components/home/DockEstilos.tsx` (server) e `CorDestaque.tsx` (client, troca `data-theme`)
- `components/home/OrganizarWidgets.tsx` (server)
- `components/home/FeitoJunto.tsx` (server, recebe as versões)
- `lib/releases.ts`: `releasesNosUltimosDias(releases, dias, agora)` com teste
- Sai: `FeatureCard.tsx` e o array `FEATURES` (os `recurso-*.jpg` ficam, o /recursos ou o OG podem usar).

Todos os mockups são `aria-hidden` e o texto ao lado carrega a informação (mesma regra do
`IslandDemo`).

## Fora do escopo
Hero, Tama, FAQ, header e footer não mudam. Nada de vídeo novo nem screenshot falso.
