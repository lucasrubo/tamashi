# Presets

## Por quê

"Igual eu uso de uma maneira, meus amigos de outro": o usuário quer guardar o jeito de usar o
Tamashi (onde mora cada widget, as docks, a aparência), trocar entre eles na hora por um widget,
mandar o seu para os amigos e já ter alguns prontos na instalação. O usuário deixou os cenários
e o recorte por nossa conta ("não sei, monte cenários e configs"); as escolhas abaixo são nossas.

## O que entra num preset

Um preset guarda a parte "jeito de usar" do `shell.json` do usuário e todo o `tokens.json` dele
(só tem visual: moldura, raio, opacidade).

Do `shell.json`, entram (chaves de cima):

- `tabs`: abas da ilha.
- `widgets`: lugares da borda, desligados, ligados (`on`), botões e "ao lado", menos
  `widgets.screens` (nomes de monitor).
- `docks`: ligadas, a dock das janelas e cada dock (borda, estilo, forma, tamanho, comportamento,
  widgets), menos `pinned`, `screen` e os atalhos (`shortcut:...`) de cada uma.
- `island`: posição, abrir com, recolhida, estilo, borda luminosa, aba Apps, bolhas de widget
  (`island.bubbles.left` com `type: "widget"`).
- `apps`: layout das janelas, menos `apps.pinned`.
- `appearance`, `mascot`, `clock`, `frame`.
- `notifications.enabled` (o sino ligado ou não). O resto de `notifications` fica.

Ficam de fora (são da pessoa ou desta máquina): idioma, atalhos, barra do Windows,
`windowBorders`, diagnóstico, Claude, notas, bandeja, telas (`screens`), apps fixados, bolhas que
não são widget, login e tudo do QSettings (recentes, conta, dispositivo).

## Aplicar

Aplicar tira do `shell.json` do usuário todas as chaves do recorte e põe as do preset por cima
(o que o preset não diz volta ao padrão do app); o `tokens.json` do usuário vira o do preset.
O pessoal sobrevive:

- dock com o mesmo id: fica com os fixados, a tela e os atalhos dela; a dock das janelas do
  preset herda os fixados da dock das janelas atual quando o id não existe aqui;
- bolhas que não são widget continuam, depois das do preset;
- `widgets.screens`, `apps.pinned` e as chaves fora do recorte não mudam.

É ao vivo: grava os dois arquivos e recarrega a config uma vez (Config::replaceUser); a ilha, as
bordas e as docks seguem a config.

"Alterado": um retrato (JSON canônico do recorte) tirado 1,5 s depois de aplicar (as docks
normalizam e mexem nos lugares cobertos) é comparado com o recorte atual. Salvar ou sobrescrever
o preset ativo tira o retrato de novo.

## Onde fica

- De fábrica: `config/presets.json` ao lado do exe (vai no instalador com o resto de `config/`).
- Do usuário: `presets.json` na pasta do usuário (junto do `shell.json`):
  `{ "active": id, "baseline": "...", "list": [ {id, name, shell, tokens} ] }`. Um de fábrica
  editado (sobrescrito/renomeado) vira uma entrada com o mesmo id; "Restaurar" apaga a entrada.
  Um de fábrica apagado vira `{id, hidden: true}`; "Restaurar presets de fábrica" traz de volta.
- Arquivo exportado: `<nome>.tamashi-preset`, JSON `{ "tamashiPreset": 1, name, shell, tokens }`.
  Importar passa pelo mesmo recorte (nada pessoal entra por um arquivo de outra pessoa).

## Presets de fábrica

Todos deixam o widget de presets à mão, para voltar.

- **Minimal**: só a ilha, com o Claude e a Pesquisa. Sem docks, sem bordas, sem Tama; desliga
  mídia, bandeja, controles e o sino. O widget de presets fica na ilha.
- **Completo**: o setup do usuário (dock embaixo que esconde sozinha, com a mídia; Áreas de
  trabalho em cima à esquerda, notificações em cima à direita, Notas na direita, controles,
  calendário e bandeja embaixo à direita; fundo preto, Tama, moldura fina). Presets na dock.
- **Dock**: estilo macOS. Dock flutuante de vidro, sempre à mostra, ícones grandes, com os presets;
  controles e notificações em cima à direita.
- **Clássico**: estilo barra do Windows. Dock colada, larga, escura, sempre à mostra, com
  Pesquisa, bandeja, controles, notificações, calendário e presets; a ilha recolhida num ponto.

## Widget de presets

Painel `presets` (como Calendário, Energia): mora na ilha (botão na fileira de cima, junto da
mídia/sino/bandeja), na borda ou numa dock; desligado por padrão (opt-in: `widgets.on`), os
presets de fábrica o ligam. Mostra a lista com o ativo marcado; clique aplica na hora e fecha.
Com mudanças desde o último aplicar, "• alterado" e "Salvar como…"/"Atualizar". Embaixo,
"Gerenciar…" abre Config > Aparência > Presets.

## Config

Aparência > Presets: lista com aplicar (clique), renomear, sobrescrever com o atual, exportar,
apagar e restaurar (de fábrica editado); "Salvar atual como…" com nome; "Importar…";
"Restaurar presets de fábrica".
