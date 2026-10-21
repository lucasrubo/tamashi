# Claude na ilha: ao vivo, permissão, pergunta e mensagem rápida (v0.4.0)

Data: 2026-10-20 · Status: alinhado

Continua a Fase 4/4b de [2026-10-16-ilha-bolhas-agentes-design.md](2026-10-16-ilha-bolhas-agentes-design.md).
Referências em [assets/claude-na-ilha/](assets/claude-na-ilha/): os prints da pessoa
([pílula ao vivo](assets/claude-na-ilha/pilula-ao-vivo.png),
[card de permissão](assets/claude-na-ilha/card-permissao.png),
[pílula de pronto](assets/claude-na-ilha/pilula-pronto.png),
[lista "Agora"](assets/claude-na-ilha/agora-lista.png)) e o mockup aprovado dos quatro momentos
([estados-ilha.html](assets/claude-na-ilha/estados-ilha.html)). O visual final segue a ilha do
Tamashi, não esses rascunhos.

## Por quê

Hoje, quando o Claude precisa de algo (uma permissão, uma resposta, a próxima instrução), é preciso
ir até o app ou o terminal. A ideia é a ilha mostrar **o que ele está fazendo** e **o que ele precisa
de você**, com contexto suficiente pra decidir na hora, e você resolver **num clique ou numa linha**
sem abrir o app.

## Objetivos

1. **Ao vivo:** a pílula mostra o ícone do Claude girando enquanto ele trabalha, a atividade
   ("Compilando", "Editando Island.qml") e o tempo do turno.
2. **Permissão num clique:** Permitir / Sempre permitir / Negar direto na ilha.
3. **Pergunta com opções:** as opções do Claude viram botões, e dá pra escrever outra resposta.
4. **Pronto + mensagem rápida:** pílula verde com o tempo. O card traz o resumo da última resposta,
   um campo pra mandar a próxima instrução e o botão "Abrir chat".
5. **Widget do Claude (aba Claude):** além do consumo que já existe, uma lista "Agora" com as
   sessões e, em cada uma, o que está rodando: status, atividade, contexto %, tempo e as **tarefas
   em segundo plano** (comandos em background, subagentes).
6. **Tudo customizável** em Config › Claude (lista abaixo).
7. **Animação no padrão do Tamashi:** a mesma forma que sai da moldura e gruda nela (smooth-min no
   `frame.frag`), as mesmas molas e tempos de `tokens.json` (`anim.spring`, `contentFadeMs`,
   `contentStaggerMs`), os mesmos estilos notch/flutuante e o mesmo aro. Os cards são estados da
   própria ilha, nunca janelas ou toasts à parte.

## Onde funciona

- **Funciona** no Claude Code no terminal e na aba **Code** do Claude Desktop. Já foi conferido
  nesta máquina em 2026-10-20: o hook `SessionStart` disparou e o transcript foi gravado em
  `~/.claude/projects` numa sessão da aba Code. As extensões de IDE devem funcionar pelo mesmo
  motivo, mas não foram testadas.
- **Verificado em 2026-10-20, no terminal** (Claude Code 2.1.296, `claude -p --model haiku`, hooks em
  `.claude/settings.local.json`): as respostas dos hooks são respeitadas. `PermissionRequest` com
  `allow` executa o comando sem diálogo; com `updatedPermissions` (`addRules`, destino
  `localSettings`) o "sempre permitir" grava a regra em `settings.local.json`; `deny` com `message`
  não executa e a mensagem chega ao Claude; `Stop` com `decision:"block"` faz o Claude continuar
  com a `reason` (e o `Stop` seguinte vem com `stop_hook_active:true`). JSONs exatos no relatório da
  Task 0.
- **Pendente, conferência manual da pessoa:** a aba **Code** do Desktop (MSIX). Falta ver se ela respeita
  a resposta dos hooks e se o hook rodando dentro do pacote consegue abrir o named pipe criado pelo
  Tamashi (fora do pacote). **Plano B (decidido):** o código mantém o interativo do Desktop atrás da
  flag `interactiveDesktop` (desligada até a conferência); desligada, o Desktop fica com o ao vivo, o
  widget e os avisos (sem segurar o hook) e o interativo só no terminal.
- **`AskUserQuestion` não foi testado:** a ferramenta não existe no modo `-p`. Formato **documentado,
  não testado:** `PreToolUse` com `permissionDecision:"allow"` e `updatedInput` = `questions` original
  + `answers: { "<texto da pergunta>": "<label escolhido>" }` ("allow" sozinho não basta). Se não
  funcionar na prática, cair no `deny` com `permissionDecisionReason` ("A pessoa respondeu pela
  ilha: ...").
- **Campos observados** (batem com a documentação, salvo onde dito): comuns `session_id`,
  `transcript_path`, `cwd`, `prompt_id`, `permission_mode`, `effort`, `hook_event_name`;
  `PermissionRequest` traz `tool_name`, `tool_input` e `permission_suggestions` (observado:
  `addDirectories` e `setMode` com `destination:"session"`; num comando composto **não** vem
  `addRules`, então a ilha monta o `addRules` ela mesma) e **não** traz `tool_use_id` (o `PreToolUse`
  anterior traz); `Stop` traz `stop_hook_active`, `last_assistant_message`, `background_tasks` (`id`,
  `type`: `shell`/`subagent`, `status`, `description`, `command`) e `session_crons`; `SubagentStart`
  só `agent_id` e `agent_type`; `SubagentStop` traz `agent_id`, `agent_type`, `agent_transcript_path`,
  `last_assistant_message`. Hooks disparados dentro de subagente carregam `agent_id`/`agent_type`.
- **Fim de comando em background:** não há evento próprio. O `PostToolUse` do Bash volta na hora com
  `tool_response.backgroundTaskId`; o `Stop` seguinte lista a tarefa em `background_tasks` com
  `status:"running"`; ao terminar, o Claude Code abre um turno novo e dispara `UserPromptSubmit` cujo
  `prompt` é um `<task-notification>` com `<task-id>` (o mesmo `backgroundTaskId`), `<tool-use-id>` e
  `<status>completed</status>`. Vale igual pra subagente em background. `Stop` com `background_tasks`
  não vazio significa "pausado esperando", não "terminou".
- **Modo de permissão:** com `permission_mode:"auto"` o `PermissionRequest` não dispara (a permissão é
  decidida antes); só em `default` (ou modo que pergunte) a ilha recebe o pedido.
- **Não funciona** no chat comum do Claude (fica na nuvem, sem hooks).
- **Codex fica fora:** entra numa 0.4.x, depois de conferir os hooks dele. A parte de sessões e do
  card deve ficar neutra o bastante pra receber outro agente depois (campo `agent` na sessão).

## Fora do escopo (non-goals)

- Mandar mensagem pra uma sessão que **já terminou** (o Claude Code não tem canal de entrada vindo de
  fora). A mensagem rápida só vale enquanto a ilha está segurando o hook `Stop` (ver abaixo).
- Iniciar sessões novas pela ilha.
- Mostrar o diff completo das edições no card.

## Anti-objetivos (seria um fracasso mesmo funcionando)

- **Deixar o Claude pior:** travar ou atrasar o Claude quando o Tamashi está fechado, travado ou
  ignorado. Com o Tamashi fora do ar, o hook sai na hora sem decidir nada, e o Claude segue o fluxo
  normal dele.
- Ficar abrindo sozinho por cima de jogo, vídeo ou app em tela cheia.
- Estragar o `~/.claude/settings.json` da pessoa (hooks e statusline que já existem).
- Cards com cara de outro app (fora do padrão de forma e animação da ilha).
- Sessões fantasma que continuam "rodando" na ilha depois que o Claude fechou.

## Como funciona

### Ponte hook → Tamashi

- O Tamashi instala hooks no `~/.claude/settings.json` pelo botão "Instalar integração" em
  Config › Claude. Faz backup antes, faz merge com os hooks que já existem e tem "Remover"
  pra restaurar.
- Cada hook chama `tamashi.exe --hook` (igual ao `--mcp` já existente: só QtCore, sem subir a
  interface), que lê o JSON do stdin e manda pra instância aberta por um canal local (named pipe /
  `QLocalSocket`, só deste usuário, sem porta de rede).
  - **Hooks informativos** (`SessionStart`, `UserPromptSubmit`, `PreToolUse`, `PostToolUse`,
    `Notification`, `SubagentStart`, `SubagentStop`, `SessionEnd`): mandam e saem.
    Precisam ser rápidos (meta < ~50 ms). Se o Tamashi não estiver aberto, saem com 0 sem saída.
  - **Hooks que esperam resposta** (`PermissionRequest`, `PreToolUse` com matcher `AskUserQuestion`,
    `Stop`): mandam e esperam a resposta da ilha até um tempo máximo. Sem resposta, saem sem decidir
    e o Claude mostra o fluxo normal dele (diálogo no app ou no terminal).
- Se `tamashi.exe` sobe rápido o bastante nesse modo ou se é preciso um `tamashi-hook.exe` mínimo
  fica a critério de quem constrói, medindo.

### Os quatro momentos

| Momento | Gatilho | O que a ilha faz | Volta pro Claude |
|---|---|---|---|
| Ao vivo | `UserPromptSubmit` / `PreToolUse` / `PostToolUse` | Pílula: ícone girando + atividade + tempo do turno | — |
| Permissão | `PermissionRequest` | Abre sozinha o card: contexto, comando/arquivo, Permitir / Sempre permitir / Negar | Decisão do hook (allow / deny / allow + regra) |
| Pergunta | `PreToolUse` em `AskUserQuestion` | Card com as opções em botões + campo "Outra resposta" | A resposta entra no lugar da pergunta |
| Pronto | `Stop` | Pílula verde + tempo (~4 s). Hover/clique abre o card: resumo, campo de resposta, "Abrir chat" | Com texto: `decision: "block"` + o texto, e o Claude continua com ele |

- **Atividade:** sai de `tool_name` + `tool_input`. Edit/Write → "Editando <arquivo>";
  Read → "Lendo <arquivo>"; Grep/Glob → "Procurando"; Bash → a `description` do comando, ou
  "Compilando" / "Testando" quando o comando parece build/teste; Agent → "Agente: <descrição>";
  sem ferramenta → "Pensando". Textos em PT-BR.
- **Ícone:** o asterisco do Claude gira enquanto ele trabalha (compilando, editando, pensando), para
  e vira ponto amarelo quando ele espera você, e vira check verde quando termina.
- **Contexto do card** (configurável): o último pedido seu nessa sessão e/ou o motivo/descrição que
  o Claude deu pra ação. Nome do projeto = nome da pasta do `cwd`.
- **Enquanto a ilha segura o hook, o diálogo do próprio Claude não aparece** (o Claude espera o hook
  antes de mostrar o dele). Por isso a espera é curta e só acontece quando dá pra responder na ilha.
- **Um timer só por aviso** (*decisão minha*): conta a partir de quando o card **aparece** (não de
  quando chegou na fila). O card fica aberto enquanto segura; se o mouse sai, ele pode recolher pro
  ponto amarelo e o clique reabre, ainda dentro do mesmo timer. Acabou o tempo: o hook solta, o pedido
  aparece no app como sempre, e o ponto amarelo vira "pendente no app" (clique = "Abrir chat").
- **Quando não segura** (*decisão minha*): o hook solta na hora, sem esperar, quando o aviso não vai
  abrir sozinho (Silêncio, tipo "só pulsar"/"nada", projeto escondido) ou quando a janela daquela
  sessão já está em foco (você está olhando pra ela). A janela da própria sessão não conta como
  "tela cheia" no Silêncio.
- **"Abrir chat":** solta o hook na hora e foca a janela da sessão. No terminal, sobe a árvore de
  processos a partir do PID do hook até achar a janela (reusa `WindowList`); no Desktop, foca a janela
  do Claude. Cuidado com o crash de clique que chama ShellExecute direto do handler QML (laço
  aninhado): abrir/focar via `launch::openLater`.
- **Várias sessões:** a pílula mostra a mais recente + "+N". Avisos que precisam de você entram numa
  fila (permissão > pergunta > pronto) e reaproveitam a fila de resumos da Fase 2.
- **Sempre permitir** (*decisão minha*): faz o mesmo que o "não perguntar de novo" do próprio Claude
  (a mesma regra e o mesmo lugar que ele usaria), pelo retorno do hook, sem editar arquivo na mão.

### Widget do Claude (aba Claude da ilha aberta)

- Mantém o que já existe em `ClaudeTab.qml` (limites 5 h / semana, tokens, 7 dias).
- Ganha a lista **"Agora"**, como no primeiro print: por sessão, o ícone de status, o projeto, a
  atividade (laranja quando espera você), o contexto % e o tempo (do turno enquanto roda,
  "há 10 min" depois que termina).
- Em cada sessão, as **tarefas em segundo plano** abertas: comandos com `run_in_background`,
  subagentes (`SubagentStart`/`SubagentStop`) e monitores, cada um com nome/descrição e há quanto
  tempo roda. Some quando termina.
- Clicar numa sessão faz o mesmo que "Abrir chat". Uma sessão com aviso pendente abre o card dela.
- **Contexto %:** o último `usage` do transcript (entrada + cache lido + cache escrito) dividido pela
  janela do modelo (1M quando o id do modelo indica, senão 200k). Lido incrementalmente, no mesmo
  esquema de offsets do `ClaudeUsage`.
- **Sessão morta:** sai com `SessionEnd`; sem eventos por muito tempo e sem processo vivo, cai pra
  "parada" e depois some.

### Config › Claude

Tudo com padrão sensato e prévia ao vivo quando fizer sentido:

- **Integração:** Instalar / Atualizar / Remover os hooks, com status ("instalada", "desatualizada").
- **Ao vivo na pílula:** liga/desliga; o que mostrar: só o ícone | ícone + atividade | ícone +
  atividade + tempo.
- **Por tipo de aviso** (permissão, pergunta, pronto): abrir o card sozinho | só pulsar a pílula |
  nada.
- **Tempo que a ilha segura o Claude** esperando você: um valor pra permissão/pergunta (padrão
  **20 s**) e outro pro "pronto" (padrão **30 s**); opções: desligado, 10 s, 20 s, 30 s, 1 min, 2 min.
  **Sem "até eu responder"** (deixaria o Claude parado pra sempre). Desligado no "pronto" = sem
  mensagem rápida, só o aviso. Se o tempo for gravado como `timeout` no `settings.json`, mudar o valor
  marca a integração como "desatualizada" (ou o hook usa um timeout fixo maior e quem corta é o
  Tamashi — decisão de quem constrói).
- **Contexto no card:** seu último pedido | motivo do Claude | os dois.
- **Botões:** mostrar "Sempre permitir"; mostrar "Abrir chat".
- **Aparência:** laranja do Claude ou a cor do tema; glifo.
- **Som** quando ele precisa de você.
- **Silêncio:** com app em tela cheia ou Não Perturbe, nada abre sozinho (só o ponto amarelo).
- **Projetos:** todos, ou esconder alguns.
- **Widget:** mostrar a lista "Agora", contexto %, tempo e tarefas em segundo plano.
- Desligar o aviso próprio do Claude Code ao instalar, pra não avisar duas vezes (conferir a chave
  atual de canal de notificação na documentação).

## O que fica com quem constrói

- O formato exato de entrada/saída de cada hook na versão atual do Claude Code (conferir na
  documentação antes: `PermissionRequest`, resposta ao `AskUserQuestion` pelo `PreToolUse`, `Stop`
  com `decision: "block"`, como gravar "sempre permitir").
- Como detectar o fim de um comando em background (transcript ou hook) e como achar a janela do
  terminal a partir do PID.
- Se o "Compilando/Testando" é por palavras no comando ou por lista configurável.
- Formato do canal local e da config em `shell.json` (seguir o padrão `claude.*` que já existe).
- Medir o custo do `--hook` por chamada e cortar o que for lento.

## Teste (no app rodando; a parte sem interface ganha teste em `tests/`)

- Terminal e aba Code do Desktop: os quatro momentos, com uma e com várias sessões.
- Tamashi fechado ou travado: o Claude não percebe diferença (sem atraso nem diálogo a mais).
- Ninguém responde: o hook solta no tempo configurado e o diálogo normal aparece.
- Tela cheia / Não Perturbe: nada abre sozinho.
- Instalar e remover a integração preserva os hooks e a statusline que já existiam.
- Matar o Claude no meio: a sessão some da ilha.
- Parser do hook, mapeamento de atividade e cálculo de contexto % com testes unitários.

## Entrega

- Versão do projeto vai pra **0.4.0**.
- Codex: 0.4.x, com spec própria depois de conferir os hooks dele.
