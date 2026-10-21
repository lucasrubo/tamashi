# Claude na ilha (v0.4.0) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A ilha mostra ao vivo o que o Claude Code está fazendo e deixa responder permissão,
pergunta e "pronto" (mensagem rápida) sem abrir o app; a aba Claude ganha a lista "Agora" com as
tarefas em segundo plano.

**Architecture:** Hooks do Claude Code chamam um executável mínimo `tamashi-hook.exe` (QtCore +
QtNetwork) que manda o JSON do hook por um named pipe (`QLocalSocket`) pra instância aberta e, nos
hooks que esperam, devolve a resposta da ilha no stdout. Dentro do Tamashi, um núcleo só-QtCore
(`hookevent`, `sessiontracker`, `contextusage`, `hookinstaller`, todos testáveis) e um singleton QML
`ClaudeSessions` que liga servidor, núcleo, janelas e a ilha. A interface reaproveita a forma, as
molas e a fila de resumo que a ilha já tem.

**Tech Stack:** C++20, Qt 6.8.3 (Core, Network, Gui, Quick), QML, Win32 (Toolhelp, EnumWindows),
CMake + Ninja via `scripts\build.cmd`.

**Spec:** `docs/superpowers/specs/2026-10-20-claude-na-ilha-design.md` (prints e mockup em
`docs/superpowers/specs/assets/claude-na-ilha/`).

## Global Constraints

- Versão do projeto: **0.4.0** (`project(tamashi VERSION 0.4.0 ...)` em `CMakeLists.txt`).
- Só Claude Code (terminal + aba Code do Desktop). Codex fica fora; a sessão carrega `agent: "claude"`.
- **Nunca deixar o Claude pior:** Tamashi fechado/travado → `tamashi-hook.exe` sai com código 0, sem
  stdout, em < 200 ms (conectar ao pipe com timeout de 150 ms). Hooks informativos: meta < ~50 ms.
- Tempo que a ilha segura: `claude.holdAsk` padrão **20** s (permissão/pergunta), `claude.holdDone`
  padrão **30** s ("pronto"); opções 0 (desligado), 10, 20, 30, 60, 120. **Sem "até eu responder".**
- O timer de cada aviso conta a partir de quando o card **aparece**, não de quando chegou na fila.
- Não segura (solta na hora, sem decisão) quando: o aviso não abre sozinho (Silêncio, modo
  `"pulse"`/`"off"`, projeto escondido) ou a janela da sessão já está em foco. A janela da própria
  sessão não conta como "tela cheia".
- "Sempre permitir" = devolver as `permission_suggestions` do próprio Claude em `updatedPermissions`.
- Timeout gravado nos hooks que esperam: **150** s fixo (maior que o maior hold); quem corta é o
  Tamashi, então mudar o hold não exige reinstalar.
- Instalação faz backup de `~/.claude/settings.json` (`settings.json.tamashi-bak`), faz merge sem
  tocar em hooks/statusline alheios e "Remover" tira só as entradas do Tamashi.
- Toda abertura/foco disparada por clique na ilha passa por `launch::openLater` / fila (crash de
  laço aninhado em handler QML).
- Animação: mesma forma da ilha (smooth-min no `frame.frag`), mesmas molas e tempos de
  `config/tokens.json` (`anim.spring`, `contentDelayMs`, `contentStaggerMs`, `contentFadeMs`);
  cards são estados da ilha, nunca janela ou toast.
- Textos em PT-BR. Cor do Claude `#d97757`.
- Commits sem linha `Co-Authored-By`.

## Review Focus

1. **Duas sessões pedindo permissão ao mesmo tempo** → a segunda espera na fila e seu timer só
   começa quando o card dela aparece; nenhuma resposta vai pra sessão errada (teste em Task 3).
2. **Claude morto no meio de um hook que espera** (o pipe do cliente fecha) → o aviso some da ilha e
   da fila na hora (teste em Task 3 + verificação em Task 6).
3. **`settings.json` inexistente, vazio, com BOM ou com hooks de outros** → instalar/remover preserva
   tudo que não é do Tamashi e não quebra com arquivo ausente (teste em Task 4).
4. **Transcript enorme ou linha final pela metade** (Claude escrevendo) → contexto % lê só o fim do
   arquivo e ignora linha incompleta (teste em Task 2).
5. **Resposta de pergunta com várias questões / multiSelect** → a ilha responde todas as questões do
   `AskUserQuestion`, não só a primeira (teste em Task 1).

---

### Task 0: Conferir o Desktop e os formatos dos hooks (descartável)

Spike sem código de produto. Resultado vai pra spec, seção "Onde funciona".

**Files:**
- Create: `scripts/claude-hook-spike.ps1` (descartável; apagar no fim da task)
- Modify: `docs/superpowers/specs/2026-10-20-claude-na-ilha-design.md` (seção "Onde funciona")

- [ ] **Step 1:** Escrever `claude-hook-spike.ps1`: lê o stdin, anexa `{evento, json}` em
  `%TEMP%\tamashi-spike.jsonl` e, conforme o evento, imprime uma resposta fixa:
  `PermissionRequest` → `{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}`;
  `PreToolUse` com `tool_name == "AskUserQuestion"` → `permissionDecision: "allow"` com
  `updatedInput` = entrada original + `answers: { <texto da 1ª pergunta>: <label da 1ª opção> }`;
  `Stop` com `stop_hook_active == false` → `{"decision":"block","reason":"diga apenas: spike ok"}`.
  Instalar à mão num `.claude/settings.local.json` de uma pasta de teste (não no global).
- [ ] **Step 2:** Rodar na pasta de teste, **no terminal** e **na aba Code do Desktop**, um pedido que
  dispare: um comando Bash que pede permissão, um `AskUserQuestion`, um comando com
  `run_in_background` e o fim do turno. Anotar para cada ambiente: a permissão passou sem diálogo?
  a pergunta foi respondida? o Claude continuou com "spike ok"? o hook do Desktop (MSIX) conseguiu
  abrir o named pipe `\\.\pipe\tamashi-spike` criado por um processo fora do pacote (teste com
  `[System.IO.Pipes.NamedPipeClientStream]`)?
- [ ] **Step 3:** No `tamashi-spike.jsonl`, anotar: campos de `PermissionRequest`
  (`permission_suggestions`, `tool_input`), se `Stop` traz `last_assistant_message`, o que chega quando
  o comando em background termina (evento e campo com o id), e os campos de `SubagentStart/Stop`.
- [ ] **Step 4:** Se `answers` em `updatedInput` não funcionar: testar `permissionDecision: "deny"` com
  `permissionDecisionReason: "A pessoa respondeu pela ilha: <resposta>"` e usar o que funcionar.
- [ ] **Step 5:** Escrever o resultado na spec ("Verificado em <data>") e, se o Desktop não respeitar
  as respostas, marcar o **plano B** (Desktop sem segurar hook) — Task 3 lê isso pela flag
  `interactiveDesktop`. Apagar o script e o `settings.local.json` de teste.
- [ ] **Step 6:** Commit: `docs(claude): resultado da verificação dos hooks no Desktop`.

### Task 1: Núcleo do evento de hook

Parse do JSON do hook, texto de atividade e montagem das respostas. Só QtCore.

**Files:**
- Create: `src/claude/hookevent.h`, `src/claude/hookevent.cpp`
- Create: `tests/claude/claude_test.cpp`
- Modify: `CMakeLists.txt` (novo alvo de console `claude_tests`, QtCore, fontes de `src/claude/*` só-QtCore)

**Interfaces:**
- Produces:
  ```cpp
  namespace claude {
  enum class Kind { SessionStart, Prompt, PreTool, PostTool, Permission, Question, Notification,
                    Stop, SubagentStart, SubagentStop, SessionEnd, Unknown };
  struct HookEvent {
      Kind kind; QString sessionId, cwd, transcriptPath, toolName, toolUseId, prompt, message;
      QJsonObject toolInput, raw; QJsonArray permissionSuggestions;
      bool stopHookActive = false; QString lastAssistantMessage; QList<qint64> ancestors;
  };
  HookEvent parseHook(const QByteArray &json, const QString &eventName);   // eventName = hook_event_name
  QString activityText(const QString &toolName, const QJsonObject &toolInput);
  QString projectName(const QString &cwd);                                // nome da pasta
  bool waitsForAnswer(Kind kind);                                          // Permission, Question, Stop
  QJsonObject permissionReply(const QString &choice /* "allow"|"always"|"deny" */, const HookEvent &e);
  QJsonObject questionReply(const QStringList &answers /* uma por pergunta */, const HookEvent &e);
  QJsonObject stopReply(const QString &text);                              // vazio → {} (não bloqueia)
  }
  ```
  `PreToolUse` com `tool_name == "AskUserQuestion"` vira `Kind::Question`.

- [ ] **Step 1: Testes que falham** em `tests/claude/claude_test.cpp` (mesmo estilo `CHECK` de
  `tests/notes/notes_test.cpp`):
  ```cpp
  CHECK(claude::activityText("Edit", {{"file_path", "E:/x/qml/Island.qml"}}) == "Editando Island.qml");
  CHECK(claude::activityText("Write", {{"file_path", "a/b.cpp"}}) == "Editando b.cpp");
  CHECK(claude::activityText("Read", {{"file_path", "a/b.cpp"}}) == "Lendo b.cpp");
  CHECK(claude::activityText("Grep", {}) == "Procurando");
  CHECK(claude::activityText("Glob", {}) == "Procurando");
  CHECK(claude::activityText("Bash", {{"command", "cmake --build build"}}) == "Compilando");
  CHECK(claude::activityText("Bash", {{"command", "bun run build"}}) == "Compilando");
  CHECK(claude::activityText("Bash", {{"command", "bun test"}}) == "Testando");
  CHECK(claude::activityText("Bash", {{"command", "ls"}, {"description", "Lista arquivos"}}) == "Lista arquivos");
  CHECK(claude::activityText("Bash", {{"command", "git status"}}) == "Rodando git status");
  CHECK(claude::activityText("Agent", {{"description", "Revisar spec"}}) == "Agente: Revisar spec");
  CHECK(claude::activityText("WebFetch", {}) == "Pesquisando");
  CHECK(claude::activityText("", {}) == "Pensando");
  CHECK(claude::projectName("E:\\Projetos26\\tamashi") == "tamashi");
  // permissão
  auto p = claude::parseHook(R"({"session_id":"s1","cwd":"E:/p/app","tool_name":"Bash",
      "tool_input":{"command":"bun run build"},"permission_suggestions":[{"type":"addRules"}]})", "PermissionRequest");
  CHECK(p.kind == claude::Kind::Permission && p.sessionId == "s1");
  auto allow = claude::permissionReply("always", p).value("hookSpecificOutput").toObject().value("decision").toObject();
  CHECK(allow.value("behavior") == "allow" && allow.value("updatedPermissions").toArray().size() == 1);
  CHECK(claude::permissionReply("deny", p)["hookSpecificOutput"]["decision"]["behavior"] == "deny");
  // pergunta com duas questões (Review Focus 5)
  auto q = claude::parseHook(R"({"session_id":"s1","tool_name":"AskUserQuestion","tool_input":{"questions":[
      {"question":"Cor?","options":[{"label":"Laranja"}]},{"question":"Tamanho?","options":[{"label":"P"}]}]}})", "PreToolUse");
  CHECK(q.kind == claude::Kind::Question);
  auto qa = claude::questionReply({"Laranja", "P"}, q);
  // formato conforme o que a Task 0 confirmou; as duas perguntas respondidas
  // stop
  CHECK(claude::stopReply("faz o commit") == QJsonObject{{"decision", "block"}, {"reason", "faz o commit"}});
  CHECK(claude::stopReply("").isEmpty());
  CHECK(claude::waitsForAnswer(claude::Kind::Stop) && !claude::waitsForAnswer(claude::Kind::PreTool));
  ```
  Completar a asserção de `qa` com o formato que a Task 0 confirmou (`updatedInput.answers` com as
  duas chaves, ou `deny` com as duas respostas no motivo).
- [ ] **Step 2:** `scripts\build.cmd` e rodar `build\claude_tests.exe` → falha (símbolos faltando).
- [ ] **Step 3:** Implementar `hookevent.cpp`. Build/teste: regex de comando
  `\b(build|cmake|make|ninja|msbuild|tsc|cargo build|go build)\b` → "Compilando";
  `\b(test|tests|jest|vitest|pytest|ctest)\b` → "Testando"; senão `description`, senão
  `"Rodando " + primeiras 2 palavras`.
- [ ] **Step 4:** `build\claude_tests.exe` → `0 falhas`, código 0.
- [ ] **Step 5:** Commit `feat(claude): núcleo dos eventos de hook`.

### Task 2: Contexto % pelo transcript

**Files:**
- Create: `src/claude/contextusage.h`, `src/claude/contextusage.cpp`
- Modify: `tests/claude/claude_test.cpp`, `CMakeLists.txt` (alvos `claude_tests` e `tamashi`)

**Interfaces:**
- Produces:
  ```cpp
  namespace claude {
  struct ContextUsage { qint64 used = 0; qint64 window = 0; QString model; double ratio() const; };
  ContextUsage readContextUsage(const QString &transcriptPath, qint64 tailBytes = 256 * 1024);
  qint64 contextWindow(const QString &model);    // "[1m]" ou "-1m" no id → 1'000'000, senão 200'000
  }
  ```
  `used` = `input_tokens + cache_read_input_tokens + cache_creation_input_tokens` do **último**
  `message.usage` de uma linha `"type":"assistant"`.

- [ ] **Step 1: Testes que falham:** transcript temporário com 3 linhas assistant (usos 1000, 5000,
  42000 com `model: "claude-opus-5-5"`) + linha final cortada pela metade →
  `used == 42000`, `window == 200000`, `ratio() ≈ 0.21`; modelo `"claude-opus-5-5[1m]"` → `window ==
  1000000`; arquivo inexistente → `used == 0`; arquivo de 5 MB com o último uso no fim → lê com
  `tailBytes` padrão e acerta (Review Focus 4).
- [ ] **Step 2:** Build + `build\claude_tests.exe` → falha.
- [ ] **Step 3:** Implementar: abrir, `seek(max(0, size - tailBytes))`, descartar a 1ª linha parcial,
  varrer de trás pra frente, ignorar linhas que não fazem parse.
- [ ] **Step 4:** `build\claude_tests.exe` → passa.
- [ ] **Step 5:** Commit `feat(claude): contexto % pelo transcript`.

### Task 3: Rastreador de sessões e fila de avisos

Estado puro (sem rede, sem janela, relógio injetado): sessões, tarefas em background e a fila de
avisos que esperam resposta.

**Files:**
- Create: `src/claude/sessiontracker.h`, `src/claude/sessiontracker.cpp`
- Modify: `tests/claude/claude_test.cpp`, `CMakeLists.txt`

**Interfaces:**
- Consumes: `claude::HookEvent`, `claude::activityText`, `claude::projectName` (Task 1).
- Produces:
  ```cpp
  namespace claude {
  enum class Status { Working, Waiting, Done, Idle };
  struct BgTask { QString id, label; qint64 startedAt; };
  struct Session { QString id, agent = "claude", project, cwd, transcriptPath, activity, lastPrompt;
                   Status status; qint64 turnStartedAt, lastEventAt, doneAt; QList<qint64> ancestors;
                   QList<BgTask> background; };
  struct Pending { quint64 id; QString sessionId; Kind kind; HookEvent event;
                   qint64 shownAt = 0 /* 0 = ainda na fila */; int holdSec; };
  class SessionTracker {
  public:
      explicit SessionTracker(std::function<qint64()> now);
      void apply(const HookEvent &e);                       // atualiza sessões/background
      quint64 enqueue(const HookEvent &e, int holdSec);      // aviso que espera; devolve id
      const Pending *current() const;                        // o que está na ilha agora (prioridade)
      void markShown(quint64 id);                            // começa o timer deste
      QList<quint64> expired() const;                        // shownAt + holdSec*1000 <= now
      void resolve(quint64 id);                              // respondido, expirou ou cliente caiu
      void dropSession(const QString &sessionId);            // SessionEnd / processo morto
      QList<Session> sessions() const;                       // mais recente primeiro
      void prune(qint64 idleMs = 10 * 60 * 1000, qint64 goneMs = 60 * 60 * 1000);
  };
  }
  ```
  Prioridade de `current()`: `Permission` > `Question` > `Stop`; empate → o que chegou primeiro.
  Background: `PreTool` com `tool_input.run_in_background == true` ou `SubagentStart` abre uma
  `BgTask`; fecha pelo sinal que a Task 0 anotou (e `SubagentStop`). `Stop` → `Done` + `doneAt`;
  `Prompt` → `Working`, `turnStartedAt = now`, `lastPrompt`. `Notification` e aviso enfileirado →
  `Waiting` (activity = mensagem); resposta/soltura → volta a `Working`.

- [ ] **Step 1: Testes que falham** (relógio falso `qint64 t`):
  - `Prompt` → sessão `Working`, `turnStartedAt == t`; `PreTool` Edit → `activity == "Editando X"`;
    `Stop` → `Done`.
  - Duas sessões com `Permission` (A em t=0, B em t=1000): `current()` é A; `markShown(A)`;
    em t=25000 `expired() == {A}` e B **não** expira (não foi mostrada); `resolve(A)` → `current()` é
    B (Review Focus 1).
  - `Permission` de A + `Stop` de B → `current()` é a permissão.
  - `dropSession(A)` com aviso pendente de A → `current()` não é mais de A (Review Focus 2).
  - `PreTool` Bash com `run_in_background: true` → 1 `BgTask` na sessão; o evento de fim → 0.
  - `SubagentStart`/`SubagentStop` → abre/fecha `BgTask`.
  - `prune`: sem evento há 11 min → `Idle`; há 61 min → some.
- [ ] **Step 2:** Build + rodar → falha.
- [ ] **Step 3:** Implementar `sessiontracker.cpp`.
- [ ] **Step 4:** Rodar → passa.
- [ ] **Step 5:** Commit `feat(claude): rastreador de sessões e fila de avisos`.

### Task 4: Instalar e remover os hooks

**Files:**
- Create: `src/claude/hookinstaller.h`, `src/claude/hookinstaller.cpp`
- Modify: `tests/claude/claude_test.cpp`, `CMakeLists.txt`

**Interfaces:**
- Produces:
  ```cpp
  namespace claude {
  // hookExe = caminho absoluto do tamashi-hook.exe. Marca cada entrada do Tamashi pelo
  // comando contendo "tamashi-hook".
  QJsonObject installHooks(QJsonObject settings, const QString &hookExe);
  QJsonObject removeHooks(QJsonObject settings);
  enum class InstallState { Missing, Installed, Outdated };   // Outdated = caminho do exe diferente
  InstallState installState(const QJsonObject &settings, const QString &hookExe);
  bool writeSettings(const QString &path, const QJsonObject &settings);  // backup .tamashi-bak antes
  QJsonObject readSettings(const QString &path);                          // ausente/vazio/BOM → {}
  }
  ```
  Eventos: `SessionStart`, `UserPromptSubmit`, `PreToolUse` (matcher `*`), `PostToolUse` (`*`),
  `PermissionRequest` (`*`, `timeout: 150`), `Notification`, `Stop` (`timeout: 150`),
  `SubagentStart`, `SubagentStop`, `SessionEnd`. Comando: `"<hookExe>"` (o evento vem em
  `hook_event_name` no stdin). Informativos com `timeout: 5`.

- [ ] **Step 1: Testes que falham** (Review Focus 3):
  - `{}` → instala 10 eventos; `installState == Installed`.
  - settings com `statusLine` e um `PreToolUse` alheio (`"command": "node x.js"`) → depois de instalar
    os dois continuam iguais; depois de remover, `settings` volta idêntico ao original.
  - instalar duas vezes não duplica entradas.
  - mesmo settings com outro `hookExe` → `Outdated`; instalar de novo troca, não duplica.
  - `readSettings` de arquivo inexistente, vazio e com BOM UTF-8 → objeto válido.
  - `writeSettings` cria `settings.json.tamashi-bak` com o conteúdo anterior e grava UTF-8 sem BOM.
- [ ] **Step 2:** Build + rodar → falha.
- [ ] **Step 3:** Implementar.
- [ ] **Step 4:** Rodar → passa.
- [ ] **Step 5:** Commit `feat(claude): instalar e remover os hooks no settings.json`.

### Task 5: `tamashi-hook.exe`

**Files:**
- Create: `src/claude/hookclient.cpp` (o `main` do executável), `src/claude/ancestors.h`,
  `src/claude/ancestors.cpp` (Win32)
- Modify: `CMakeLists.txt` (alvo `tamashi-hook`, console, só `Qt6::Core Qt6::Network`, saída ao lado
  do `tamashi.exe`; `windeployqt` não precisa de nada a mais), `installer/tamashi.iss` (já copia
  `dist\Tamashi\*`; conferir que `scripts\package.cmd` copia o novo exe)

**Interfaces:**
- Produces:
  - `QList<qint64> processAncestors(qint64 pid, int max = 12);` — `CreateToolhelp32Snapshot`, do pai
    até a raiz.
  - Protocolo do pipe `tamashi-claude` (`QLocalSocket`): cliente manda **uma linha** JSON
    `{"event": <hook_event_name>, "payload": <stdin>, "ancestors": [pids], "wait": bool}`; se `wait`,
    lê **uma linha** `{"output": <objeto ou null>}`; `output` não nulo → escreve no stdout.
  - `wait = true` só pra `PermissionRequest`, `Stop` e `PreToolUse` de `AskUserQuestion`.

- [ ] **Step 1:** Implementar `hookclient.cpp`: lê stdin inteiro, pega `hook_event_name`,
  `connectToServer("tamashi-claude")` com `waitForConnected(150)`; falhou → `return 0` sem saída.
  Com `wait`, `waitForReadyRead(150000)`; pipe fechado ou timeout → `return 0` sem saída.
- [ ] **Step 2:** Verificar sem Tamashi aberto:
  `echo {"hook_event_name":"Stop"} | build\tamashi-hook.exe` → sem saída, código 0, e
  `Measure-Command` < 200 ms.
- [ ] **Step 3:** Verificar o custo com um servidor de teste: `Measure-Command` de 20 chamadas de
  `PreToolUse` com o Tamashi aberto (depois da Task 6) — média < 50 ms; anotar no commit.
- [ ] **Step 4:** Commit `feat(claude): tamashi-hook.exe, ponte dos hooks pro Tamashi`.

### Task 6: Singleton `ClaudeSessions`

Liga o pipe, o rastreador, a config e as janelas; expõe tudo pro QML.

**Files:**
- Create: `src/claude/claudesessions.h`, `src/claude/claudesessions.cpp`
- Modify: `CMakeLists.txt` (fontes no `qt_add_qml_module`), `src/main.cpp` (nada se o singleton for
  criado pelo QML; conferir)

**Interfaces:**
- Consumes: Tasks 1–5.
- Produces (QML singleton `ClaudeSessions`, **não** construível por padrão — ver memória dos
  singletons):
  ```cpp
  Q_PROPERTY(QVariantList sessions NOTIFY sessionsChanged)
  //   cada item: {id, project, activity, status: "working"|"waiting"|"done"|"idle", turnStartedAt,
  //               doneAt, contextRatio, background: [{id, label, startedAt}], hidden}
  Q_PROPERTY(QVariantMap live NOTIFY liveChanged)        // sessão mais recente working + "more"
  Q_PROPERTY(QVariantMap pending NOTIFY pendingChanged)  // aviso na ilha ou {}:
  //   {id, kind: "permission"|"question"|"done", project, context: {prompt, reason},
  //    command, file, questions: [{question, options:[{label, description}], multiSelect}],
  //    summary, holdSec, shownAt, queued}
  Q_PROPERTY(InstallState installState NOTIFY installStateChanged)
  Q_INVOKABLE void shown(quint64 id);                       // o card apareceu → timer começa
  Q_INVOKABLE void answerPermission(quint64 id, const QString &choice);   // allow|always|deny
  Q_INVOKABLE void answerQuestion(quint64 id, const QStringList &answers);
  Q_INVOKABLE void sendMessage(quint64 id, const QString &text);          // "pronto"
  Q_INVOKABLE void release(quint64 id);                     // solta sem decidir
  Q_INVOKABLE void openChat(const QString &sessionId);      // solta pendentes da sessão + foca
  Q_INVOKABLE void install(); Q_INVOKABLE void uninstall();
  signals: void attention(QString sessionId, QString kind); // pra pulso/som
  ```

- [ ] **Step 1:** Servidor `QLocalServer::listen("tamashi-claude")` (remover nome antigo antes). Cada
  conexão lê uma linha → `parseHook` → `tracker.apply`. Se `wait`:
  - decidir **soltar na hora** (`write {"output":null}` e fechar) quando: o modo do tipo em
    `claude.alerts.<tipo>` não é `"open"`; `claude.quiet` e `Shell.fullscreenApp` e a janela em tela
    cheia não é da sessão; projeto em `claude.hiddenProjects`; a janela em primeiro plano pertence a
    `ancestors` (`GetWindowThreadProcessId(GetForegroundWindow())`); hold do tipo é 0; plano B da
    Task 0 e o ancestral é o Claude Desktop.
  - senão `tracker.enqueue(e, hold)` e guardar o socket por `id`.
- [ ] **Step 2:** Socket que desconecta antes da resposta → `tracker.resolve(id)` (Review Focus 2).
  Timer de 500 ms: `expired()` → `release`; `prune()`; contexto % relido por sessão no máximo a cada
  5 s (reusa offsets por arquivo, como `ClaudeUsage`).
- [ ] **Step 3:** Respostas montadas com `permissionReply` / `questionReply` / `stopReply`; escreve
  `{"output": ...}\n`, `flush`, fecha. `openChat`: solta os pendentes da sessão e, via
  `QTimer::singleShot(0, …)`, acha a 1ª janela visível de nível superior cujo pid está em
  `ancestors` (`EnumWindows`) e chama o mesmo caminho de `WindowList::activate(hwnd)`.
- [ ] **Step 4:** Verificar no app: `scripts\build.cmd`, abrir o Tamashi, instalar (chamada
  temporária via console QML ou já pelo botão da Task 9) e, numa sessão de terminal, conferir com
  `console.log(JSON.stringify(ClaudeSessions.sessions))` que projeto, atividade, status e contexto %
  batem; matar o `claude` no meio de um pedido de permissão → `pending` vira `{}`.
- [ ] **Step 5:** Commit `feat(claude): ClaudeSessions liga hooks, sessões e ilha`.

### Task 7: Pílula ao vivo e ícone do Claude

**Files:**
- Create: `qml/island/ClaudeGlyph.qml`
- Modify: `qml/island/IslandWindow.qml` (largura/estado da pílula ao vivo, ao lado de `peeking`),
  `qml/island/Island.qml` (conteúdo da pílula), `CMakeLists.txt` (QML novo)

**Interfaces:**
- Produces: `ClaudeGlyph { property string status /* working|waiting|done|idle */; property color
  tint; property real size }` — asterisco de 8 raios girando (1 volta / 1,6 s) em `working`; para e
  vira ponto amarelo `#f5c84b` em `waiting`; check verde `#3ccf6e` em `done`; troca com cross-fade
  `contentFadeMs`.
- Consumes: `ClaudeSessions.live`, `Config.shell.claude.*`.

- [ ] **Step 1:** Pílula: com `claude.live !== false` e `ClaudeSessions.live.status` em
  `working|waiting`, a pílula troca a hora por `ClaudeGlyph` + atividade + tempo do turno
  (`m:ss`), conforme `claude.liveShow`: `"icon"` | `"activity"` | `"full"` (padrão `"full"`). Mais
  sessões → `+N` no fim. A largura cresce com a mesma mola do `peekLong`. Um resumo de notificação
  (`peeking`) ganha da pílula ao vivo enquanto dura.
- [ ] **Step 2:** `done` → pílula verde "Pronto · <projeto>" + tempo do turno por ~4 s (o mesmo
  `peekTimer`), depois volta à hora.
- [ ] **Step 3:** Ilha nas laterais (`vertical`): só o glifo, sem texto.
- [ ] **Step 4:** Verificar no app com uma sessão rodando: pílula muda com "Compilando 0:02", glifo
  gira, depois check verde; screenshot por `PrintWindow` (ver memória do ambiente).
- [ ] **Step 5:** Commit `feat(ilha): Claude ao vivo na pílula`.

### Task 8: Cards de permissão, pergunta e pronto

**Files:**
- Create: `qml/island/ClaudeCard.qml`
- Modify: `qml/island/IslandWindow.qml` (estado "card do Claude": tamanho e forma, recorte de
  clique), `qml/island/Island.qml`, `CMakeLists.txt`

**Interfaces:**
- Consumes: `ClaudeSessions.pending`, `shown/answerPermission/answerQuestion/sendMessage/release/openChat`,
  `ClaudeGlyph`.
- Produces: `ClaudeCard { required property var pending; signal dismissed() }`.

- [ ] **Step 1:** Com `pending.id` novo e modo `"open"`, a ilha cresce da pílula pro card com a mola
  da ilha (mesmo caminho do expand, tamanho pelo `implicitHeight` do card, largura ~500 px) e chama
  `ClaudeSessions.shown(id)` quando a animação termina. Layout pelos prints: cabeçalho (glifo,
  título, projeto em cinza, "aguardando m:ss" à direita), linha de contexto conforme
  `claude.context` (`"prompt"` | `"reason"` | `"both"`, padrão `"both"`), bloco monoespaçado do
  comando/arquivo, botões em pílula (primário claro).
- [ ] **Step 2:** Tipos: permissão (Permitir / Sempre permitir — some com `claude.showAlways === false`
  — / Negar); pergunta (uma opção por linha com número e descrição, `multiSelect` marca várias,
  campo "Outra resposta…" + Enviar; várias perguntas → uma de cada vez, envia todas no fim); pronto
  (resumo da última resposta, campo "Responder ao Claude…" + Enviar, "Abrir chat ↗" se
  `claude.showOpenChat !== false`). Enter envia; Esc = `release`.
- [ ] **Step 3:** Mouse sai do card por `tokens.island.collapseDelayMs` → recolhe pro ponto amarelo
  (pílula com `ClaudeGlyph status: "waiting"`); clique reabre o mesmo `pending` (timer continua).
  Expirou/solto → ponto vira "Pendente no app" por 4 s; clique = `openChat`.
- [ ] **Step 4:** Todo clique que muda o estado chama o invokable e só depois anima (as chamadas do
  C++ já adiam o trabalho pesado); "Abrir chat" passa por `openChat` (que usa `singleShot`).
- [ ] **Step 5:** Modos `claude.alerts.<permission|question|done>` = `"pulse"` → só pulsa a pílula
  em laranja (`attention`), sem card; `"off"` → nada. `claude.sound` → toca o som de aviso do
  sistema em `attention`.
- [ ] **Step 6:** Verificar no app, no terminal: pedir um comando → Permitir na ilha → o Claude
  segue sem diálogo; Negar → o Claude recebe a negação; "Sempre permitir" → o mesmo comando não
  pergunta de novo; `AskUserQuestion` com 2 perguntas → as duas respondidas; fim do turno → digitar
  "faz o commit" → o Claude continua. Ignorar por 20 s → o diálogo normal aparece no terminal.
  Repetir na aba Code do Desktop (ou confirmar o plano B). Screenshot de cada card.
- [ ] **Step 7:** Commit `feat(ilha): responder o Claude pela ilha`.

### Task 9: Lista "Agora" na aba Claude e Config › Claude

**Files:**
- Create: `qml/tabs/ClaudeSessionList.qml`
- Modify: `qml/tabs/ClaudeTab.qml` (lista abaixo dos cards de uso), `qml/config/ClaudeSettings.qml`,
  `CMakeLists.txt`

**Interfaces:**
- Consumes: `ClaudeSessions.sessions`, `openChat`, `install/uninstall/installState`.

- [ ] **Step 1:** `ClaudeSessionList`: título "AGORA", uma linha por sessão (não `hidden`): glifo,
  projeto em negrito, atividade (laranja quando `waiting`), contexto % num chip, tempo (`m:ss` do
  turno; "há N min" depois de `done`, cor `#d97757` quando working/waiting). Embaixo de cada sessão,
  as tarefas em segundo plano em linhas menores ("⟳ bun run dev · 4 min"). Entra/sai com o stagger
  de `contentStaggerMs`. Clique → `openChat`. Cada parte some com `claude.widget.<sessions|context|
  time|background> === false`.
- [ ] **Step 2:** `ClaudeSettings.qml` (mesmo padrão `SettingRow`/`Toggle`/`Segmented`/`Stepper`,
  seção "Funcionalidades · Claude"), chaves e padrões:
  `claude.live` (true) · `claude.liveShow` ("full") · `claude.alerts.permission|question|done`
  ("open") · `claude.holdAsk` (20) · `claude.holdDone` (30) · `claude.context` ("both") ·
  `claude.showAlways` (true) · `claude.showOpenChat` (true) · `claude.color` ("claude" | "theme") ·
  `claude.glyph` ("asterisk" | "tama": a Tama em `SoulItem` `quality: "tiny"` no lugar do asterisco) ·
  `claude.sound` (false) · `claude.quiet` (true) · `claude.hiddenProjects` ([], chips com
  `RemovableChip`, adicionar pelos projetos vistos) · `claude.widget.*` (true). Linha "Integração com
  o Claude Code" com estado e botões Instalar/Atualizar/Remover + `SettingNote` explicando o backup.
  Ao instalar, desligar o aviso próprio do Claude Code (`preferredNotifChannel`, conferir valor na
  doc) — e restaurar ao remover.
- [ ] **Step 3:** Verificar no app: cada chave muda o comportamento ao vivo; instalar/remover com um
  `settings.json` que já tem statusline → statusline intacta.
- [ ] **Step 4:** Commit `feat(claude): lista Agora e Config do Claude na ilha`.

### Task 10: Versão 0.4.0 e passada final

**Files:**
- Modify: `CMakeLists.txt:2` (`VERSION 0.4.0`), `docs/superpowers/specs/2026-10-16-ilha-bolhas-agentes-design.md`
  (Fase 4/4b marcadas como feitas, link pra spec nova)

- [ ] **Step 1:** Trocar a versão; `scripts\build.cmd`; `build\claude_tests.exe` passa.
- [ ] **Step 2:** Passada da seção "Teste" da spec: terminal e Desktop, uma e várias sessões,
  Tamashi fechado (o Claude não percebe), ninguém responde, tela cheia/Não Perturbe, instalar/remover,
  matar o Claude no meio.
- [ ] **Step 3:** Commit `chore: update project version to 0.4.0`.
