# Kit de vídeo do Tamashi

O visual, as regras e os componentes de todo filme do Tamashi. Cada roteiro aponta para cá e só acrescenta a história.
Fontes: o app rodando (prints de 2026-10-21 em `ref/`), `site/app/globals.css`, `site/lib/tokens.ts`, `config/tokens.json`, `site/SKILL.md`, specs em `docs/superpowers/specs/`. Quando este arquivo e o repositório discordarem, vale o repositório.

## Brief (da entrevista, 2026-10-21)
- Passa em: hero do site (loop mudo) **e** versão de lançamento. Formato 16:9, 1920x1080. Duração 20 a 30 s.
- Música: mudo. Grade fixa de 120 BPM (1 tempo = 0,5 s, 1 compasso = 2 s). A versão com som fica para depois, se vier uma faixa licenciada.
- Tem que mostrar: Claude na ilha, widgets, Pesquisa (Win + digitar), Apps fixados e janelas, Controles, Temas de cor.
- Ingredientes: a Tama (alma) carrega a marca · frases grandes entre cenas, palavra por palavra · magic moves · cursor clicando e digitando, moldura da tela, logos de integração.
- Final: "A barra do Windows virou uma ilha viva." (frase do hero do site).

## Regras
- Português do Brasil, frases curtas e diretas, sem travessão longo (tom do site, `site/app/page.tsx`).
- Fonte Geist, a mesma do site (`site/app/layout.tsx`). Sem mono, a não ser comando no card de permissão do Claude (o app usa).
- Cantos: ilha 22 px (`--radius-island`), cards internos 12 px (`--radius-tile`), pílulas e chips arredondados por inteiro.
- Superfícies só do app: ilha `#0e0e12`, card interno com borda `#26262f`, campo `#1b1b1f`, linha selecionada `#2e2f34`. Nada de cartões inventados, brilho, partículas ou gradiente roxo (`site/SKILL.md`).
- Sombra só a da ilha (`--shadow-island`).

## Quadro (1920x1080, 60 fps, escuro)
- Enquadramento: a tela do Windows inteira, com a moldura do Tamashi (`--color-frame #040406`, borda `rgb(255 255 255 / .09)`, raio 25) e a ilha encaixada no topo. Papel de parede próprio, desenhado no código (`src/videos/hero/Wallpaper.tsx`): uma onda de luz sobre preto, quente no vale e fria nas pontas, que respira uma vez por filme. Nada de arte de terceiros (o `fundo.png` do usuário é a arte da Apple, descartado em 2026-10-21).
- Frases: Geist 600, 128 a 150 px, `#ececf1`, palavras-chave na cor de destaque. No máximo 6 palavras e 2 linhas (o final tem 7, exceção aprovada por ser a frase do hero).
- Cenas: só o texto da própria interface; conteúdo a 100 px das bordas. A ilha aparece ampliada (1,6x a 2x) para ler em 1080p.

## Cores (medidas nos prints)
| Token | Valor | Uso |
|---|---|---|
| fundo da página / ilha | `#0e0e12` | ilha e fundo dos cortes de frase |
| moldura | `#040406` | moldura da tela |
| fg | `#ececf1` | texto |
| muted | `#8e8e9c` | texto secundário, ícones das abas |
| card | `#16161c` + borda `#26262f` | cards da aba Claude, notas |
| campo | `#1b1b1f` | busca |
| selecionado | `#2e2f34` | linha ativa, aba ativa |
| barra vazia | `#27272c` | trilho das barras de uso |
| Claude | `#d97757` | asterisco, barras de uso, tempo do turno |
| pronto | `#3fb950` (a medir na pílula verde) | check de sessão |
| destaques | `#d6dae3` `#f5837a` `#76c9f9` `#a07df2` `#88e7c0` | os cinco temas (`lib/tokens.ts`) |

Hex em tudo que anima.

## Elementos de assinatura
| Elemento | Visual | Fonte | No filme |
|---|---|---|---|
| Abas em ícone | 4 ícones (Apps, Áreas de trabalho, Notas, Pesquisa), ativa num círculo `#2e2f34` | `ref/apps.png` | troca de aba no tempo |
| Anel de uso | anel laranja no canto esquerdo da ilha | `ref/apps.png` | enche com o uso |
| Pílula do Claude | glifo + atividade + tempo em laranja | `ref/pilula-claude.png`, spec claude-na-ilha | tempo conta no quadro |
| Bolhas | círculos ao lado da pílula, contador vermelho | `ref/pilula-claude.png` | entram com a mola |
| Glifo do Claude | asterisco de 8 pétalas, 1 volta / 1,6 s | `qml/island/ClaudeGlyph.qml` | redesenhado em SVG, giro por quadro |

## A Tama
- A alma do Tamashi: partículas em WebGL2 (`site/components/Soul.tsx`, shaders em `site/lib/soul/`).
- No filme: gêmea por quadro. Mesmo shader e mesmos uniforms, mas `uTime`/`uFire` calculados de `t` com passo fixo, sem `requestAnimationFrame`.
- Estados: calm (branco), thinking (roxo), happy (azul), alert (vermelho) (`lib/soul/states.ts`). Nunca triste.
- Uma só instância no filme, com `placement(t)`: centro da tela, ao lado das frases, na pílula.

## Cursor
- Seta do Windows (não a do macOS do kit). Clique = leve achatamento e o alvo reage.

## Componentes
| Precisa | Componente | No filme |
|---|---|---|
| Ilha | `components/IslandDemo.tsx` | **redesenho**: o demo do site está desatualizado frente ao app, e usa `motion` (relógio próprio) |
| Tama | `components/Soul.tsx` | **gêmea por quadro** (rAF + estado interno) |
| Tokens | `lib/tokens.ts` | importa como está (puro) |
| Ícones de apps | prints | redesenho simples ou PNG em `public/` |

## Movimento
- Mola da ilha: stiffness 260, damping 24, mass 1 (`lib/tokens.ts`, traduzida da SpringAnimation do Qt).
- Magic moves numa mola de ~150/20 (padrão da skill), a ilha é o elemento que viaja.

## O que pode afirmar
- Faz: pílula com o Claude ao vivo (atividade e tempo), permissão num clique (Permitir / Sempre permitir / Negar), mensagem rápida, aba Claude com "Agora" e uso da sessão/semana; pesquisa de apps, conta e web; apps fixados com reordenar; áreas de trabalho; notas; mídia; temas de cor e transparência; widgets nas bordas da tela (spec 2026-10-16).
- Não faz: chat completo dentro da ilha (o card tem "Abrir chat", que leva ao app). Não mostrar a ilha conversando como um chat.
- Frases aprovadas: "A barra do Windows virou uma ilha viva.", "Tudo a um gesto de distância".
- A confirmar: "O Claude trabalha. Você acompanha."

## Workspace
- `site/videos/`: pacote próprio com Remotion fixo numa versão exata, `@` apontando para `site/`.
- `ref/` (prints com dados pessoais) e `out/` ficam fora do git.
