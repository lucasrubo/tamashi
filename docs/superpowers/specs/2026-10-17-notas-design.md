# Notas do Tamashi

Notas locais, tipo Obsidian, na ilha e para as IAs (MCP). Nada sai do PC.

## Decisões

| Tema | Decisão |
|------|---------|
| Formato | Um `.md` por nota, pastas de verdade. Abre no Obsidian, vai para OneDrive/git. |
| Onde | Padrão `Documentos\Tamashi\Notas`; Config > Notas troca (`notes.root` no shell.json). |
| Imagens | Coladas no editor viram `anexos/<nota>-<data>.png` na pasta da nota, referenciadas por `![](anexos/...)`. |
| Checkbox | `- [ ]` / `- [x]`, clicável no editor. |
| Lixeira | Apagar move para `.lixeira/` dentro da pasta de notas (recuperável). |
| Metadados | `.tamashi.json` na raiz: notas fixadas e quem editou por último (`claude`, quando e o pedido). |
| IA | `tamashi.exe --mcp`: servidor MCP por stdio (Claude Desktop, Claude Code e outros). Só mexe dentro da pasta de notas. |
| Ilha | Aba Notas: pastas, lista e editor (preview aprovado). Nas laterais, uma coluna por vez. |
| Borda | "Notas" é um painel como os outros: Enviar para um canto vira widget. |
| Tela cheia | Botão na aba: abre numa janela própria (maximiza); minimizar devolve para onde estava. |

## MCP

Ferramentas (JSON Schema nos `inputSchema`):

- `notas_listar(pasta?)`: pastas e notas de uma pasta (raiz sem `pasta`).
- `nota_ler(caminho)`.
- `notas_buscar(texto, limite?)`: no título e no texto, com trecho.
- `nota_criar(caminho, conteudo, motivo?)`: erro se já existe.
- `nota_editar(caminho, procurar?, trocar?, acrescentar?, motivo?)`: troca um trecho que aparece uma vez só, ou acrescenta no fim.
- `nota_mover(de, para)`: nota ou pasta.
- `pasta_criar(caminho)`.
- `nota_apagar(caminho)`: vai para a lixeira.

Caminhos são relativos à pasta de notas, com `/`; `.md` é opcional. Recusa `..`, caminho absoluto, nomes que começam com `.` e notas acima de 1 MB.

Conectar: Config > Notas > "Conectar ao Claude" grava o servidor no `claude_desktop_config.json` e mostra o comando do Claude Code (`claude mcp add tamashi -- "<exe>" --mcp`).

## Fases

1. Núcleo (`NotesStore`, só QtCore) e `--mcp`, com testes nativos.
2. Aba Notas: editor com imagens coladas e checkboxes, atualização ao vivo (vigia da pasta).
3. Painel na borda e janela de tela cheia.
