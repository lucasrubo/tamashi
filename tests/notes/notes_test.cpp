// Testes do núcleo das notas e do servidor MCP (só QtCore; rodam fora do
// Windows também): tests/notes/run.sh.
#include "notes/mcpserver.h"
#include "notes/notesstore.h"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QTemporaryDir>

#include <cstdio>

static int failures = 0;
#define CHECK(cond) do { if (!(cond)) { ++failures; std::fprintf(stderr, "FALHOU %s:%d: %s\n", __FILE__, __LINE__, #cond); } } while (0)

static QJsonObject rpc(McpServer &s, int id, const QString &method, const QJsonObject &params = {})
{
    const QJsonObject msg{{"jsonrpc", "2.0"}, {"id", id}, {"method", method}, {"params", params}};
    return QJsonDocument::fromJson(s.handle(QJsonDocument(msg).toJson(QJsonDocument::Compact))).object();
}

static QString callText(McpServer &s, const QString &name, const QJsonObject &args, bool *error = nullptr)
{
    const QJsonObject r = rpc(s, 9, "tools/call", {{"name", name}, {"arguments", args}}).value("result").toObject();
    if (error)
        *error = r.value("isError").toBool();
    return r.value("content").toArray().at(0).toObject().value("text").toString();
}

int main(int argc, char *argv[])
{
    QCoreApplication app(argc, argv);
    QTemporaryDir tmp;
    const QString root = tmp.path() + "/Notas";
    NotesStore store(root);

    // caminhos: nada sai da raiz
    CHECK(store.notePath("Serviço/Reunião") == "Serviço/Reunião.md");
    CHECK(store.notePath("a\\b.md") == "a/b.md");
    for (const char *bad : {"../fora", "/etc/passwd", "C:/Windows/x", ".tamashi.json", "a/../../b", ".lixeira/x", "a/.git/x", "nome?", ""})
        CHECK(store.notePath(QString::fromUtf8(bad)).isEmpty());
    CHECK(store.folderPath("") == "");
    CHECK(store.folderPath("../x") == "\x01");

    // criar, ler, editar
    QString created;
    CHECK(store.create("Serviço/Reunião com a Acme", "# Acme\n- [ ] revisar contrato\n", &created));
    CHECK(created == "Serviço/Reunião com a Acme.md");
    CHECK(!store.create("Serviço/Reunião com a Acme.md", "x"));
    QString text;
    CHECK(store.read("Serviço/Reunião com a Acme", &text) && text.contains("revisar"));
    CHECK(store.replace("Serviço/Reunião com a Acme", "- [ ] revisar", "- [x] revisar"));
    CHECK(store.read("Serviço/Reunião com a Acme", &text) && text.contains("- [x] revisar"));
    CHECK(!store.replace("Serviço/Reunião com a Acme", "não existe", "y"));
    CHECK(store.append("Serviço/Reunião com a Acme", "- [ ] ligar"));
    CHECK(store.read("Serviço/Reunião com a Acme", &text) && text.endsWith("- [ ] ligar"));
    CHECK(store.write("Pessoal/Lista", "a\na\n"));
    CHECK(!store.replace("Pessoal/Lista", "a", "b")); // aparece duas vezes

    // pastas e listas
    CHECK(store.makeFolder("Serviço/Clientes"));
    CHECK(!store.makeFolder("../x"));
    CHECK(store.folders() == QStringList({"Pessoal", "Serviço", "Serviço/Clientes"}));
    CHECK(store.count("") == 2 && store.count("Serviço") == 1);
    const auto entries = store.list("Serviço");
    CHECK(entries.size() == 2 && entries.at(0).folder && entries.at(1).path == "Serviço/Reunião com a Acme.md");

    // busca sem acento e sem caixa
    const auto hits = store.search("reuniao ACME contrato", 10);
    CHECK(hits.size() == 1 && hits.at(0).path == "Serviço/Reunião com a Acme.md");
    CHECK(store.search("nada disso", 10).isEmpty());

    // fixar, quem editou, mover leva junto, apagar vai para a lixeira
    store.setPinned("Serviço/Reunião com a Acme", true);
    store.recordEdit("Serviço/Reunião com a Acme", "claude", "organize");
    CHECK(store.pinned() == QStringList({"Serviço/Reunião com a Acme.md"}));
    QString moved;
    CHECK(store.move("Serviço", "Trabalho", &moved) && moved == "Trabalho");
    CHECK(store.pinned() == QStringList({"Trabalho/Reunião com a Acme.md"}));
    CHECK(store.lastEdit("Trabalho/Reunião com a Acme").value("by").toString() == "claude");
    CHECK(!store.move("Trabalho", "Trabalho/dentro"));
    CHECK(store.remove("Trabalho/Reunião com a Acme"));
    CHECK(!store.exists("Trabalho/Reunião com a Acme"));
    CHECK(QDir(root + "/.lixeira").entryList(QDir::Files).size() == 1);
    CHECK(store.pinned().isEmpty());
    CHECK(store.list("").size() == 2); // .lixeira e .tamashi.json não aparecem

    // MCP
    McpServer mcp(root, "0.0.0");
    CHECK(McpServer::aiName({{"name", "claude-ai"}, {"version", "1"}}) == "Claude");
    CHECK(McpServer::aiName({{"name", "cursor-vscode"}}) == "Cursor");
    CHECK(McpServer::aiName({{"name", "Visual Studio Code"}}) == "Copilot");
    CHECK(McpServer::aiName({{"name", "minha-ia"}, {"title", "Minha IA"}}) == "Minha IA");
    CHECK(McpServer::aiName({}) == "IA");
    const QJsonObject init = rpc(mcp, 1, "initialize", {{"protocolVersion", "2025-06-18"},
                                                       {"clientInfo", QJsonObject{{"name", "gemini-cli-mcp-client"}}}}).value("result").toObject();
    CHECK(init.value("serverInfo").toObject().value("name").toString() == "tamashi");
    CHECK(init.value("capabilities").toObject().contains("tools"));
    CHECK(mcp.handle(R"({"jsonrpc":"2.0","method":"notifications/initialized"})").isEmpty());
    const QJsonArray tools = rpc(mcp, 2, "tools/list").value("result").toObject().value("tools").toArray();
    CHECK(tools.size() == 8);
    bool err = false;
    CHECK(callText(mcp, "nota_criar", {{"caminho", "Serviço/Deploy"}, {"conteudo", "- [ ] cache"}, {"motivo", "anotar deploy"}}, &err).startsWith("Criada") && !err);
    CHECK(callText(mcp, "nota_editar", {{"caminho", "Serviço/Deploy"}, {"procurar", "- [ ] cache"}, {"trocar", "- [x] cache"}}, &err).startsWith("Atualizada") && !err);
    CHECK(callText(mcp, "nota_ler", {{"caminho", "Serviço/Deploy"}}) == "- [x] cache");
    CHECK(store.lastEdit("Serviço/Deploy").value("by").toString() == "Gemini");
    CHECK(callText(mcp, "notas_listar", {{"pasta", "Serviço"}}).contains("Serviço/Deploy.md"));
    CHECK(callText(mcp, "notas_buscar", {{"texto", "cache"}}).contains("Serviço/Deploy.md"));
    callText(mcp, "nota_ler", {{"caminho", "../../segredo"}}, &err);
    CHECK(err);
    callText(mcp, "notas_listar", {{"pasta", "Nao existe"}}, &err);
    CHECK(err);
    CHECK(callText(mcp, "nota_apagar", {{"caminho", "Serviço/Deploy"}}, &err).contains("lixeira") && !err);
    CHECK(rpc(mcp, 3, "nada/disso").contains("error"));
    CHECK(QJsonDocument::fromJson(mcp.handle("{quebrado")).object().value("error").toObject().value("code").toInt() == -32700);
    CHECK(store.lastEdit("Serviço/Deploy").isEmpty()); // apagada sai dos metadados

    std::printf(failures ? "notas: %d falha(s)\n" : "notas ok\n", failures);
    return failures ? 1 : 0;
}
