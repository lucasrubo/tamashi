#include "filesearch.h"

#include <QDebug>
#include <QDir>
#include <QStringList>

#include <windows.h>
#include <msdasc.h>
#include <oledb.h>
#include <searchapi.h>
#include <shlobj.h>

#include <condition_variable>
#include <functional>
#include <memory>
#include <mutex>
#include <thread>

namespace {

using filesearch::Hit;

// DBGUID_DEFAULT, sem depender de INITGUID/oledb GUIDs
const GUID kDbGuidDefault = {0xc8b521fb, 0x5cf3, 0x11ce, {0xad, 0xe5, 0x00, 0xaa, 0x00, 0x44, 0x77, 0x3d}};

template <typename T>
struct Com {
    T *p = nullptr;
    ~Com() { if (p) p->Release(); }
    T **operator&() { return &p; }
    T *operator->() const { return p; }
    explicit operator bool() const { return p != nullptr; }
};

constexpr DBLENGTH kMaxChars = 1024;

// Só as pastas pessoais: o índice também cobre pastas de jogos e programas
// dentro do perfil, que só poluem a busca.
QString personalScopes()
{
    const KNOWNFOLDERID *folders[] = {&FOLDERID_Desktop, &FOLDERID_Documents, &FOLDERID_Downloads,
                                      &FOLDERID_Pictures, &FOLDERID_Music, &FOLDERID_Videos};
    QStringList scopes;
    for (const KNOWNFOLDERID *id : folders) {
        PWSTR path = nullptr;
        if (SUCCEEDED(SHGetKnownFolderPath(*id, 0, nullptr, &path))) {
            QString url = QDir::fromNativeSeparators(QString::fromWCharArray(path));
            url.replace(QStringLiteral("'"), QStringLiteral("''"));
            scopes << QStringLiteral("SCOPE='file:%1'").arg(url);
        }
        CoTaskMemFree(path);
    }
    return scopes.isEmpty() ? QStringLiteral("SCOPE='file:'") : scopes.join(QStringLiteral(" OR "));
}

struct Column {
    DBSTATUS status;
    DBLENGTH length;
    wchar_t value[kMaxChars];
};

struct Row {
    Column path;
    Column name;
};

QString columnText(const Column &c)
{
    if (c.status != DBSTATUS_S_OK)
        return {};
    return QString::fromWCharArray(c.value, int(c.length / sizeof(wchar_t)));
}

// Conexão com o Windows Search: abrir (gerenciador, catálogo, fonte OLE DB,
// sessão) é o que demora, e a primeira vez ainda carrega o provedor. Fica
// aberta na thread de busca e é reaproveitada por todas as consultas.
struct Connection {
    Com<ISearchQueryHelper> helper;
    Com<IDBCreateCommand> commandFactory;
    bool ready = false;
};

void reset(Connection &c)
{
    if (c.helper.p) { c.helper.p->Release(); c.helper.p = nullptr; }
    if (c.commandFactory.p) { c.commandFactory.p->Release(); c.commandFactory.p = nullptr; }
    c.ready = false;
}

bool open(Connection &c)
{
    if (c.ready)
        return true;
    reset(c);
    Com<ISearchManager> manager;
    Com<ISearchCatalogManager> catalog;
    if (FAILED(CoCreateInstance(__uuidof(CSearchManager), nullptr, CLSCTX_LOCAL_SERVER, IID_PPV_ARGS(&manager)))
        || FAILED(manager->GetCatalog(L"SystemIndex", &catalog))
        || FAILED(catalog->GetQueryHelper(&c.helper))) {
        qWarning() << "filesearch: Windows Search indisponível";
        reset(c);
        return false;
    }

    // Só nomes de arquivo, sem atalhos (.lnk já aparecem como apps). ItemUrl traz o caminho real; ItemPathDisplay vem traduzido
    // ("C:\Usuários") e não abre.
    ISearchQueryHelper *helper = c.helper.p;
    helper->put_QuerySelectColumns(L"System.ItemUrl,System.ItemNameDisplay");
    helper->put_QueryContentProperties(L"System.ItemNameDisplay");
    const std::wstring where = (QStringLiteral("AND (") + personalScopes() + QStringLiteral(")")
                                + QStringLiteral(" AND System.FileExtension <> '.lnk'"
                                                 " AND NOT System.ItemUrl LIKE '%/node_modules/%'"
                                                 " AND NOT System.ItemUrl LIKE '%/.git/%'"))
                                   .toStdWString();
    helper->put_QueryWhereRestrictions(where.c_str());
    helper->put_QuerySorting(L"System.Search.Rank DESC");

    LPWSTR connection = nullptr;
    if (FAILED(helper->get_ConnectionString(&connection))) {
        reset(c);
        return false;
    }
    Com<IDataInitialize> init;
    Com<IDBInitialize> source;
    Com<IDBCreateSession> sessionFactory;
    const bool ok = SUCCEEDED(CoCreateInstance(__uuidof(MSDAINITIALIZE), nullptr, CLSCTX_INPROC_SERVER,
                                               IID_PPV_ARGS(&init)))
                    && SUCCEEDED(init->GetDataSource(nullptr, CLSCTX_INPROC_SERVER, connection,
                                                     __uuidof(IDBInitialize), reinterpret_cast<IUnknown **>(&source)))
                    && SUCCEEDED(source->Initialize())
                    && SUCCEEDED(source->QueryInterface(IID_PPV_ARGS(&sessionFactory)))
                    && SUCCEEDED(sessionFactory->CreateSession(nullptr, __uuidof(IDBCreateCommand),
                                                               reinterpret_cast<IUnknown **>(&c.commandFactory)));
    CoTaskMemFree(connection);
    if (!ok) {
        reset(c);
        return false;
    }
    c.ready = true;
    return true;
}

// Uma consulta na conexão aberta. false = a conexão caiu (refazer e tentar
// de novo); true com lista vazia = não achou nada.
bool runQuery(Connection &c, const QString &trimmed, int max, QList<Hit> &hits)
{
    c.helper->put_QueryMaxResults(max);
    LPWSTR sql = nullptr;
    const std::wstring userQuery = trimmed.toStdWString();
    if (FAILED(c.helper->GenerateSQLFromUserQuery(userQuery.c_str(), &sql)))
        return false;

    Com<ICommandText> command;
    Com<IRowset> rows;
    Com<IAccessor> accessor;
    const bool ok = SUCCEEDED(c.commandFactory->CreateCommand(nullptr, __uuidof(ICommandText),
                                                              reinterpret_cast<IUnknown **>(&command)))
                    && SUCCEEDED(command->SetCommandText(kDbGuidDefault, sql))
                    && SUCCEEDED(command->Execute(nullptr, __uuidof(IRowset), nullptr, nullptr,
                                                  reinterpret_cast<IUnknown **>(&rows)))
                    && rows && SUCCEEDED(rows->QueryInterface(IID_PPV_ARGS(&accessor)));
    CoTaskMemFree(sql);
    if (!ok)
        return false;

    DBBINDING bindings[2]{};
    const DBBYTEOFFSET offsets[2] = {offsetof(Row, path), offsetof(Row, name)};
    for (int i = 0; i < 2; ++i) {
        DBBINDING &b = bindings[i];
        b.iOrdinal = DBORDINAL(i + 1);
        b.obStatus = offsets[i] + offsetof(Column, status);
        b.obLength = offsets[i] + offsetof(Column, length);
        b.obValue = offsets[i] + offsetof(Column, value);
        b.dwPart = DBPART_VALUE | DBPART_LENGTH | DBPART_STATUS;
        b.dwMemOwner = DBMEMOWNER_CLIENTOWNED;
        b.eParamIO = DBPARAMIO_NOTPARAM;
        b.cbMaxLen = sizeof(wchar_t) * kMaxChars;
        b.wType = DBTYPE_WSTR;
    }
    HACCESSOR handle = 0;
    if (FAILED(accessor->CreateAccessor(DBACCESSOR_ROWDATA, 2, bindings, sizeof(Row), &handle, nullptr)))
        return false;

    auto row = std::make_unique<Row>();
    HROW buffer[1];
    HROW *fetched = buffer;
    DBCOUNTITEM count = 0;
    while (hits.size() < max && rows->GetNextRows(DB_NULL_HCHAPTER, 0, 1, &count, &fetched) == S_OK && count) {
        if (SUCCEEDED(rows->GetData(buffer[0], handle, row.get()))) {
            // "file:C:/Users/..." -> "C:\Users\..."
            QString path = columnText(row->path);
            if (path.startsWith(QLatin1StringView("file:"), Qt::CaseInsensitive))
                path = QDir::toNativeSeparators(path.mid(5));
            if (!path.isEmpty())
                hits.append({columnText(row->name), path});
        }
        rows->ReleaseRows(count, buffer, nullptr, nullptr, nullptr);
    }
    accessor->ReleaseAccessor(handle, nullptr);
    return true;
}

// Thread de busca: COM próprio, a conexão aberta e só o pedido mais novo
// (digitando rápido, os do meio são descartados).
struct Worker {
    std::mutex lock;
    std::condition_variable wake;
    bool started = false;
    bool hasJob = false;
    QString text;
    int max = 0;
    std::function<void(QList<Hit>)> done;
};

Worker &worker()
{
    static Worker w;
    return w;
}

void workerLoop()
{
    CoInitializeEx(nullptr, COINIT_MULTITHREADED);
    Connection conn;
    // Aquecimento: abre a conexão (e o provedor) antes da primeira Pesquisa.
    if (open(conn)) {
        QList<Hit> ignored;
        runQuery(conn, QStringLiteral("tamashi"), 1, ignored);
    }
    Worker &w = worker();
    for (;;) {
        QString text;
        int max = 0;
        std::function<void(QList<Hit>)> done;
        {
            std::unique_lock<std::mutex> guard(w.lock);
            w.wake.wait(guard, [&w] { return w.hasJob; });
            text = w.text;
            max = w.max;
            done = std::move(w.done);
            w.hasJob = false;
        }
        QList<Hit> hits;
        if (open(conn) && !runQuery(conn, text, max, hits)) {
            // Conexão caiu (serviço reiniciou...): reabre e tenta uma vez.
            hits.clear();
            reset(conn);
            if (open(conn))
                runQuery(conn, text, max, hits);
        }
        if (done)
            done(hits);
    }
}

void ensureWorker()
{
    Worker &w = worker();
    std::lock_guard<std::mutex> guard(w.lock);
    if (w.started)
        return;
    w.started = true;
    std::thread(workerLoop).detach();
}

} // namespace

namespace filesearch {

void warmUp()
{
    ensureWorker();
}

void queryAsync(const QString &text, int max, std::function<void(QList<Hit>)> done)
{
    const QString trimmed = text.trimmed();
    if (trimmed.isEmpty() || max <= 0) {
        done({});
        return;
    }
    ensureWorker();
    Worker &w = worker();
    {
        std::lock_guard<std::mutex> guard(w.lock);
        w.text = trimmed;
        w.max = max;
        w.done = std::move(done);
        w.hasJob = true;
    }
    w.wake.notify_one();
}

} // namespace filesearch
