# App em pt-BR e inglês (i18n) — design

Backlog #7. O Tamashi tem todo o texto da interface fixo em português. Queremos
pt-BR (nativo, padrão) e inglês, trocando na Config sem reiniciar.

## Tamanho

- QML: ~400 textos (Config pesa mais: Claude, Aparência, Notas; depois as abas).
- C++: ~60 textos que chegam à tela — erros da conta, do uso do Claude, das
  notas (alguns já com `tr()`), atividade das sessões do Claude ("Editando x"),
  atalhos de configurações do Windows na pesquisa, nome "Sem título".
- Calendário com `Qt.locale("pt_BR")` fixo.
- Fora: o servidor MCP das notas (`--mcp`, fala com IAs, não com a pessoa) e
  logs/diagnóstico ficam em português.

## Opções

**A. `qsTr` + Qt Linguist (recomendada).** O texto em português continua no
código como está, só embrulhado: `text: qsTr("Bordas das janelas")`. O CMake
(`qt_add_translations`) roda o `lupdate`, que junta tudo num
`i18n/tamashi_en.ts`; o `lrelease` gera o `.qm` embutido nos recursos do exe.
Trocar de idioma = trocar o `QTranslator` e chamar `QQmlEngine::retranslate()`,
que reavalia todo binding com `qsTr` — troca ao vivo, sem reiniciar.
- Prós: padrão do Qt, cobre QML e C++ com a mesma ferramenta, plurais
  (`%n`), o Linguist mostra o que falta traduzir, texto sem tradução cai no
  português (nada quebra quando uma sessão nova esquece de traduzir).
- Contras: precisa rodar o alvo `update_translations` para o `.ts` pegar
  textos novos; o `.ts` é XML (verboso, mas dá para editar à mão).

**B. Tabela própria** (`I18n.t("config.system.borders")` lendo um JSON).
- Prós: JSON simples.
- Contras: inventar chaves para 450 textos, nenhuma ferramenta acha o que
  falta, a troca ao vivo exige todo binding depender de uma propriedade de
  idioma, C++ precisa de outro caminho, sem plurais.

## Desenho (opção A)

**Idioma-fonte é o pt-BR.** Não há `tamashi_pt_BR.qm`: com o português
escolhido não se carrega tradutor nenhum. Só existe `i18n/tamashi_en.ts`.

**CMake.** `find_package(Qt6 ... LinguistTools)`, `qt_standard_project_setup(
I18N_SOURCE_LANGUAGE pt_BR I18N_TRANSLATED_LANGUAGES en)` e
`qt_add_translations(tamashi TS_FILE_DIR i18n RESOURCE_PREFIX /i18n)`. O build
normal só compila o `.qm`; `cmake --build build --target update_translations`
atualiza o `.ts` com textos novos.

**Troca em C++.** `Config` ganha `language` (em `shell.json`, `"pt-BR"` padrão,
ou `"en"`). Um `Language` pequeno (em `src/config/`) aplica na partida e quando
o valor muda: remove/instala o `QTranslator`, `QLocale::setDefault`,
`engine.retranslate()`, e expõe `Language.locale` (nome do locale) para o
QML. Textos montados em C++ e guardados (ex.: atividade da sessão do Claude,
erro de login) usam `tr()` na hora em que são montados; os que já estão na
tela trocam no próximo evento — aceitável.

**Config.** Linha "Idioma" em Config > Sistema, primeira da seção, com o
`Segmented` de sempre: `Português` / `English` (os nomes não são traduzidos,
para quem caiu no idioma errado achar o seu). A pesquisa da Config acha por
"idioma language".

**Seções da Config.** Hoje o nome da seção ("Aparência · Tema e cores") é
chave e texto ao mesmo tempo. A chave continua em português; só a exibição
passa por `qsTranslate("Section", nome)` (lista com `QT_TRANSLATE_NOOP` para o
`lupdate` achar). Comparações com texto exibido (ex.: `label !== "Enviar
feedback"`) passam a usar um id.

**Pesquisa da Config.** Casa com o rótulo traduzido + seção traduzida + as
`keywords` (que já misturam pt e en; continuam como estão).

**Datas.** O calendário passa a usar `Qt.locale(Language.locale)`; o "21 de
outubro" vira formato do locale.

**Para as sessões em paralelo (docks, Organizar widgets).** Regra única: todo
texto novo de interface entra em português dentro de `qsTr("…")` (QML) ou
`tr("…")` (C++). Quem quiser já deixa a tradução: roda `update_translations`
e preenche no `i18n/tamashi_en.ts`. Se esquecer, o texto aparece em
português no modo inglês até alguém traduzir. Vai uma nota no CLAUDE/README.

## Verificação

Build passa; `lupdate` não acusa texto sem `qsTr` nas pastas tocadas (busca
por `text: "` etc.); no app rodando, trocar o idioma na Config e conferir por
captura: ilha, abas, Config inteira, calendário, um erro vindo do C++.
