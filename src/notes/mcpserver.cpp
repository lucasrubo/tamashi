#include "mcpserver.h"

#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>

namespace {

constexpr auto kProtocol = "2025-06-18";

QJsonObject prop(const QString &type, const QString &description)
{
    return {{QStringLiteral("type"), type}, {QStringLiteral("description"), description}};
}

QJsonObject tool(const QString &name, const QString &description, const QJsonObject &props,
                 const QStringList &required, bool readOnly, bool destructive = false)
{
    QJsonObject schema{{QStringLiteral("type"), QStringLiteral("object")}, {QStringLiteral("properties"), props}};
    if (!required.isEmpty())
        schema.insert(QStringLiteral("required"), QJsonArray::fromStringList(required));
    return {{QStringLiteral("name"), name},
            {QStringLiteral("description"), description},
            {QStringLiteral("inputSchema"), schema},
            {QStringLiteral("annotations"), QJsonObject{{QStringLiteral("readOnlyHint"), readOnly},
                                                        {QStringLiteral("destructiveHint"), destructive}}}};
}

QJsonObject reply(const QJsonValue &id, const QJsonObject &result)
{
    return {{QStringLiteral("jsonrpc"), QStringLiteral("2.0")}, {QStringLiteral("id"), id},
            {QStringLiteral("result"), result}};
}

QJsonObject failure(const QJsonValue &id, int code, const QString &message)
{
    return {{QStringLiteral("jsonrpc"), QStringLiteral("2.0")}, {QStringLiteral("id"), id},
            {QStringLiteral("error"), QJsonObject{{QStringLiteral("code"), code}, {QStringLiteral("message"), message}}}};
}

// Pedaço do nome que o cliente manda -> marca.
const QList<QPair<QLatin1String, QLatin1String>> kKnownAis{
    {QLatin1String("claude"), QLatin1String("Claude")},
    {QLatin1String("cursor"), QLatin1String("Cursor")},
    {QLatin1String("windsurf"), QLatin1String("Windsurf")},
    {QLatin1String("gemini"), QLatin1String("Gemini")},
    {QLatin1String("codex"), QLatin1String("Codex")},
    {QLatin1String("chatgpt"), QLatin1String("ChatGPT")},
    {QLatin1String("openai"), QLatin1String("ChatGPT")},
    {QLatin1String("copilot"), QLatin1String("Copilot")},
    {QLatin1String("visual studio code"), QLatin1String("Copilot")},
    {QLatin1String("lm studio"), QLatin1String("LM Studio")},
    {QLatin1String("lmstudio"), QLatin1String("LM Studio")},
    {QLatin1String("zed"), QLatin1String("Zed")},
    {QLatin1String("cline"), QLatin1String("Cline")},
    {QLatin1String("continue"), QLatin1String("Continue")},
};

QString when(const QDateTime &t)
{
    return t.toString(QStringLiteral("yyyy-MM-dd HH:mm"));
}

} // namespace

QString McpServer::aiName(const QJsonObject &clientInfo)
{
    const QString title = clientInfo.value(QStringLiteral("title")).toString().trimmed();
    const QString name = clientInfo.value(QStringLiteral("name")).toString().trimmed();
    const QString both = (title + u' ' + name).toLower();
    for (const auto &[key, brand] : kKnownAis)
        if (both.contains(key))
            return brand;
    const QString raw = !title.isEmpty() ? title : name;
    return raw.isEmpty() ? QStringLiteral("IA") : raw.left(40);
}

McpServer::McpServer(const QString &root, const QString &version)
    : m_store(root)
    , m_version(version)
{
}

QByteArray McpServer::handle(const QByteArray &line)
{
    QJsonParseError err{};
    const QJsonDocument doc = QJsonDocument::fromJson(line, &err);
    if (err.error != QJsonParseError::NoError || !doc.isObject())
        return QJsonDocument(failure(QJsonValue::Null, -32700, QStringLiteral("JSON inválido"))).toJson(QJsonDocument::Compact);

    const QJsonObject msg = doc.object();
    const QString method = msg.value(QStringLiteral("method")).toString();
    // Sem id: notificação (initialized, cancelled...), não responde.
    if (!msg.contains(QStringLiteral("id")))
        return {};
    const QJsonValue id = msg.value(QStringLiteral("id"));
    const QJsonObject params = msg.value(QStringLiteral("params")).toObject();

    QJsonObject out;
    if (method == QLatin1String("initialize")) {
        const QString asked = params.value(QStringLiteral("protocolVersion")).toString();
        m_client = aiName(params.value(QStringLiteral("clientInfo")).toObject());
        out = reply(id, {
            {QStringLiteral("protocolVersion"), asked.isEmpty() ? QString::fromLatin1(kProtocol) : asked},
            {QStringLiteral("capabilities"), QJsonObject{{QStringLiteral("tools"), QJsonObject{}}}},
            {QStringLiteral("serverInfo"), QJsonObject{{QStringLiteral("name"), QStringLiteral("tamashi")},
                                                      {QStringLiteral("title"), QStringLiteral("Tamashi Notas")},
                                                      {QStringLiteral("version"), m_version}}},
            {QStringLiteral("instructions"), QStringLiteral(
                "Notas do Tamashi, em Markdown, na pasta de notas do usuário (fica no PC dele). "
                "Caminhos relativos com '/', por exemplo 'Serviço/Reunião com a Acme' (o .md é opcional). "
                "Para mudar uma nota, prefira nota_editar (troca um trecho ou acrescenta) a reescrever tudo. "
                "Checklists: '- [ ] item' e '- [x] feito'. Diga em 'motivo' o que foi pedido: aparece para o usuário na nota.")},
        });
    } else if (method == QLatin1String("ping")) {
        out = reply(id, {});
    } else if (method == QLatin1String("tools/list")) {
        out = reply(id, tools());
    } else if (method == QLatin1String("tools/call")) {
        out = reply(id, call(params.value(QStringLiteral("name")).toString(),
                             params.value(QStringLiteral("arguments")).toObject()));
    } else {
        out = failure(id, -32601, QStringLiteral("Método desconhecido: %1").arg(method));
    }
    return QJsonDocument(out).toJson(QJsonDocument::Compact);
}

QJsonObject McpServer::tools() const
{
    const auto s = [](const QString &d) { return prop(QStringLiteral("string"), d); };
    const QJsonObject motivo{{QStringLiteral("motivo"), s(QStringLiteral("O que o usuário pediu, em poucas palavras (aparece na nota)."))}};
    auto with = [&](QJsonObject o) {
        for (auto it = motivo.begin(); it != motivo.end(); ++it)
            o.insert(it.key(), it.value());
        return o;
    };
    QJsonArray list{
        tool(QStringLiteral("notas_listar"), QStringLiteral("Lista as pastas e notas de uma pasta (sem 'pasta', a raiz). Notas vêm com a data da última mudança."),
             {{QStringLiteral("pasta"), s(QStringLiteral("Pasta relativa, ex.: 'Serviço/Clientes'. Vazio = raiz."))}}, {}, true),
        tool(QStringLiteral("nota_ler"), QStringLiteral("Lê uma nota (Markdown)."),
             {{QStringLiteral("caminho"), s(QStringLiteral("Caminho da nota, ex.: 'Serviço/Pendências'."))}}, {QStringLiteral("caminho")}, true),
        tool(QStringLiteral("notas_buscar"), QStringLiteral("Busca no título e no texto de todas as notas (sem acento e sem caixa). Devolve caminho e um trecho."),
             {{QStringLiteral("texto"), s(QStringLiteral("Palavras a buscar (todas precisam aparecer)."))},
              {QStringLiteral("limite"), prop(QStringLiteral("integer"), QStringLiteral("Máximo de resultados (padrão 20)."))}},
             {QStringLiteral("texto")}, true),
        tool(QStringLiteral("nota_criar"), QStringLiteral("Cria uma nota nova (erro se já existir). Cria as pastas do caminho."),
             with({{QStringLiteral("caminho"), s(QStringLiteral("Caminho da nota nova."))},
                   {QStringLiteral("conteudo"), s(QStringLiteral("Texto em Markdown."))}}),
             {QStringLiteral("caminho"), QStringLiteral("conteudo")}, false),
        tool(QStringLiteral("nota_editar"), QStringLiteral("Muda uma nota: troca 'procurar' (que precisa aparecer uma vez só) por 'trocar', ou acrescenta 'acrescentar' no fim. Use 'reescrever' só para substituir o texto todo."),
             with({{QStringLiteral("caminho"), s(QStringLiteral("Caminho da nota."))},
                   {QStringLiteral("procurar"), s(QStringLiteral("Trecho exato a trocar."))},
                   {QStringLiteral("trocar"), s(QStringLiteral("Texto novo no lugar do trecho (vazio apaga o trecho)."))},
                   {QStringLiteral("acrescentar"), s(QStringLiteral("Texto para pôr no fim da nota."))},
                   {QStringLiteral("reescrever"), s(QStringLiteral("Texto novo inteiro da nota."))}}),
             {QStringLiteral("caminho")}, false),
        tool(QStringLiteral("nota_mover"), QStringLiteral("Move ou renomeia uma nota ou pasta."),
             {{QStringLiteral("de"), s(QStringLiteral("Caminho atual."))}, {QStringLiteral("para"), s(QStringLiteral("Caminho novo."))}},
             {QStringLiteral("de"), QStringLiteral("para")}, false),
        tool(QStringLiteral("pasta_criar"), QStringLiteral("Cria uma pasta (e as de cima, se faltarem)."),
             {{QStringLiteral("caminho"), s(QStringLiteral("Caminho da pasta, ex.: 'Serviço/Reuniões'."))}},
             {QStringLiteral("caminho")}, false),
        tool(QStringLiteral("nota_apagar"), QStringLiteral("Manda uma nota ou pasta para a lixeira das notas (dá para recuperar)."),
             {{QStringLiteral("caminho"), s(QStringLiteral("Nota ou pasta."))}}, {QStringLiteral("caminho")}, false, true),
    };
    return {{QStringLiteral("tools"), list}};
}

QJsonObject McpServer::text(const QString &body, bool error) const
{
    return {{QStringLiteral("content"), QJsonArray{QJsonObject{{QStringLiteral("type"), QStringLiteral("text")},
                                                              {QStringLiteral("text"), body}}}},
            {QStringLiteral("isError"), error}};
}

QJsonObject McpServer::call(const QString &name, const QJsonObject &a)
{
    const auto arg = [&](const char *key) { return a.value(QLatin1String(key)).toString(); };
    const QString why = arg("motivo");
    const auto edited = [&](const QString &path) { m_store.recordEdit(path, m_client, why); };

    if (name == QLatin1String("notas_listar")) {
        const QString folder = m_store.folderPath(arg("pasta"));
        if (folder == QLatin1String("\x01"))
            return text(QStringLiteral("Pasta inválida: %1").arg(arg("pasta")), true);
        if (!QFileInfo(m_store.absolute(folder)).isDir())
            return text(QStringLiteral("Pasta não encontrada: %1").arg(folder), true);
        const QList<NotesStore::Entry> entries = m_store.list(folder);
        QStringList lines;
        for (const NotesStore::Entry &e : entries)
            lines << (e.folder ? QStringLiteral("[pasta] %1/ (%2 notas)").arg(e.path).arg(m_store.count(e.path))
                               : QStringLiteral("%1 (%2)").arg(e.path, when(e.modified)));
        return text(lines.isEmpty() ? QStringLiteral("(vazia)") : lines.join(u'\n'));
    }
    if (name == QLatin1String("nota_ler")) {
        QString content;
        if (!m_store.read(arg("caminho"), &content))
            return text(m_store.error(), true);
        return text(content);
    }
    if (name == QLatin1String("notas_buscar")) {
        const int limit = a.value(QStringLiteral("limite")).toInt(20);
        const QList<NotesStore::Hit> hits = m_store.search(arg("texto"), qBound(1, limit, 100));
        QStringList lines;
        for (const NotesStore::Hit &h : hits)
            lines << QStringLiteral("%1 — %2").arg(h.path, h.snippet);
        return text(lines.isEmpty() ? QStringLiteral("Nada encontrado.") : lines.join(u'\n'));
    }
    if (name == QLatin1String("nota_criar")) {
        QString created;
        if (!m_store.create(arg("caminho"), arg("conteudo"), &created))
            return text(m_store.error(), true);
        edited(created);
        return text(QStringLiteral("Criada: %1").arg(created));
    }
    if (name == QLatin1String("nota_editar")) {
        const QString path = arg("caminho");
        bool ok = false;
        if (a.contains(QStringLiteral("reescrever"))) {
            if (!m_store.exists(path))
                return text(QStringLiteral("Nota não encontrada: %1").arg(path), true);
            ok = m_store.write(path, arg("reescrever"));
        } else if (a.contains(QStringLiteral("procurar"))) {
            ok = m_store.replace(path, arg("procurar"), arg("trocar"));
        } else if (a.contains(QStringLiteral("acrescentar"))) {
            ok = m_store.append(path, arg("acrescentar"));
        } else {
            return text(QStringLiteral("Mande 'procurar' e 'trocar', 'acrescentar' ou 'reescrever'."), true);
        }
        if (!ok)
            return text(m_store.error(), true);
        edited(path);
        return text(QStringLiteral("Atualizada: %1").arg(m_store.notePath(path)));
    }
    if (name == QLatin1String("nota_mover")) {
        QString moved;
        if (!m_store.move(arg("de"), arg("para"), &moved))
            return text(m_store.error(), true);
        return text(QStringLiteral("Movida para %1").arg(moved));
    }
    if (name == QLatin1String("pasta_criar")) {
        if (!m_store.makeFolder(arg("caminho")))
            return text(m_store.error(), true);
        return text(QStringLiteral("Pasta pronta: %1").arg(m_store.folderPath(arg("caminho"))));
    }
    if (name == QLatin1String("nota_apagar")) {
        if (!m_store.remove(arg("caminho")))
            return text(m_store.error(), true);
        return text(QStringLiteral("Foi para a lixeira das notas: %1").arg(arg("caminho")));
    }
    return text(QStringLiteral("Ferramenta desconhecida: %1").arg(name), true);
}
