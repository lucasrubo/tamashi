#include "appsearch.h"
#include "filesearch.h"
#include "windowlist.h"

#include <QClipboard>
#include <QCoreApplication>
#include <QDesktopServices>
#include <QDir>
#include <QFileInfo>
#include <QPointer>
#include <QThreadPool>
#include <QGuiApplication>
#include <QJSEngine>
#include <QRegularExpression>
#include <QUrl>

#include <windows.h>
#include <shellapi.h>
#include <shlobj.h>
#include <shobjidl.h>

namespace {

constexpr int kMaxResults = 8;
constexpr int kMaxFiles = 3;
// Janelas que casam com o texto (sem texto, até kMaxResults).
constexpr int kMaxWindows = 3;

// Pontua o nome contra a busca: começo do nome > começo de palavra >
// iniciais > trecho. -1 = não combina.
int score(const QString &name, const QString &q)
{
    if (name.startsWith(q))
        return 1000 - name.size();
    const int at = name.indexOf(q);
    if (at > 0) {
        const QChar before = name.at(at - 1);
        return (before.isLetterOrNumber() ? 250 : 800) - at;
    }
    // Iniciais das palavras ("vsc" -> "visual studio code").
    QString initials;
    bool wordStart = true;
    for (QChar c : name) {
        if (c.isLetterOrNumber()) {
            if (wordStart)
                initials += c;
            wordStart = false;
        } else {
            wordStart = true;
        }
    }
    return q.size() >= 2 && initials.startsWith(q) ? 300 - name.size() : -1;
}

// Só aceita expressões de calculadora: dígitos, operadores, parênteses.
bool looksLikeMath(const QString &q)
{
    static const QRegularExpression re(QStringLiteral(R"(^[\d\s\.\,\+\-\*\/\(\)\^%]+$)"));
    return re.match(q).hasMatch() && q.contains(QRegularExpression(QStringLiteral(R"([\+\-\*\/\^%])")))
           && q.contains(QRegularExpression(QStringLiteral(R"(\d)")));
}

QString evaluate(QString expr)
{
    expr.replace(u',', u'.').replace(u'^', QStringLiteral("**"));
    QJSEngine js;
    const QJSValue v = js.evaluate(expr);
    if (v.isError() || !v.isNumber() || !std::isfinite(v.toNumber()))
        return {};
    return QLocale(QLocale::Portuguese, QLocale::Brazil).toString(v.toNumber(), 'g', 12);
}

} // namespace

AppSearch::AppSearch(QObject *parent)
    : QAbstractListModel(parent)
{
    m_fileDebounce.setSingleShot(true);
    m_fileDebounce.setInterval(120);
    connect(&m_fileDebounce, &QTimer::timeout, this, &AppSearch::queryFiles);
}

void AppSearch::refreshIndex()
{
    // As janelas mudam o tempo todo: refaz a busca mesmo com o índice novo.
    if (!m_indexedAt.isValid() || m_indexedAt.secsTo(QDateTime::currentDateTime()) >= 60)
        buildIndex();
    search();
}

void AppSearch::buildIndex()
{
    m_apps.clear();
    IShellItem *folder = nullptr;
    if (FAILED(SHGetKnownFolderItem(FOLDERID_AppsFolder, KF_FLAG_DEFAULT, nullptr, IID_PPV_ARGS(&folder))))
        return;

    IEnumShellItems *items = nullptr;
    if (SUCCEEDED(folder->BindToHandler(nullptr, BHID_EnumItems, IID_PPV_ARGS(&items)))) {
        IShellItem *item = nullptr;
        while (items->Next(1, &item, nullptr) == S_OK) {
            LPWSTR display = nullptr, parsing = nullptr;
            if (SUCCEEDED(item->GetDisplayName(SIGDN_NORMALDISPLAY, &display))
                && SUCCEEDED(item->GetDisplayName(SIGDN_PARENTRELATIVEPARSING, &parsing))) {
                const QString name = QString::fromWCharArray(display);
                m_apps.append({name, name.toLower(), QString::fromWCharArray(parsing)});
            }
            CoTaskMemFree(display);
            CoTaskMemFree(parsing);
            item->Release();
        }
        items->Release();
    }
    folder->Release();
    m_indexedAt = QDateTime::currentDateTime();
}

void AppSearch::setQuery(const QString &query)
{
    if (query == m_query)
        return;
    m_query = query;
    emit queryChanged();
    if (!m_indexedAt.isValid())
        buildIndex();
    search();
}

void AppSearch::search()
{
    const QString q = m_query.trimmed().toLower();
    m_windows.clear();
    m_local.clear();
    m_files.clear();

    // Janelas abertas: pelo título ou pelo nome do app.
    for (const WindowList::Open &w : WindowList::openWindows()) {
        if (m_windows.size() >= (q.isEmpty() ? kMaxResults : kMaxWindows))
            break;
        if (!q.isEmpty() && score(w.title.toLower(), q) < 0 && score(w.app.toLower(), q) < 0)
            continue;
        m_windows.append({QStringLiteral("window"), w.title,
                          w.app.isEmpty() ? QStringLiteral("Aberta") : w.app, QString::number(w.hwnd)});
    }

    if (!q.isEmpty()) {
        if (looksLikeMath(q)) {
            const QString value = evaluate(q);
            if (!value.isEmpty())
                m_local.append({QStringLiteral("calc"), value, m_query.trimmed() + QStringLiteral(" ="), value});
        }

        QList<std::pair<int, const App *>> ranked;
        for (const App &app : std::as_const(m_apps)) {
            const int s = score(app.lower, q);
            if (s >= 0)
                ranked.append({s, &app});
        }
        std::stable_sort(ranked.begin(), ranked.end(),
                         [](const auto &a, const auto &b) { return a.first > b.first; });
        for (const auto &[s, app] : ranked) {
            if (m_local.size() >= kMaxResults - 1)
                break;
            m_local.append({QStringLiteral("app"), app->name, QStringLiteral("App"), app->parsingName});
        }
    }

    compose();
    // Arquivos: espera a digitação parar um instante antes de ir ao índice.
    ++m_generation;
    if (q.size() >= 2)
        m_fileDebounce.start();
    else
        m_fileDebounce.stop();
}

void AppSearch::queryFiles()
{
    const quint64 generation = m_generation;
    const QString text = m_query.trimmed();
    QPointer<AppSearch> self(this);
    QThreadPool::globalInstance()->start([self, generation, text] {
        const HRESULT com = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
        const QList<filesearch::Hit> hits = filesearch::query(text, kMaxFiles);
        if (SUCCEEDED(com))
            CoUninitialize();
        QMetaObject::invokeMethod(QCoreApplication::instance(), [self, generation, hits] {
            // Resposta de uma busca antiga: o texto já mudou.
            if (!self || generation != self->m_generation)
                return;
            self->m_files.clear();
            for (const filesearch::Hit &h : hits)
                self->m_files.append({QStringLiteral("file"), h.name, QFileInfo(h.path).dir().dirName(), h.path});
            self->compose();
        }, Qt::QueuedConnection);
    });
}

void AppSearch::compose()
{
    // Janelas abertas primeiro, calculadora e apps, depois arquivos, e a web
    // por último; apps cedem lugar para caber tudo na ilha. Sem texto, só as
    // janelas.
    QList<Result> out = m_windows;
    if (!m_query.trimmed().isEmpty()) {
        const int room = kMaxResults - 1 - int(m_files.size()) - int(m_windows.size());
        out += m_local.mid(0, qMax(0, room));
        out += m_files;
        out.append({QStringLiteral("web"), m_query.trimmed(), QStringLiteral("Pesquisar na web"),
                    m_query.trimmed()});
    }

    beginResetModel();
    m_results = out;
    endResetModel();
    emit countChanged();
}

int AppSearch::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : int(m_results.size());
}

QVariant AppSearch::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() >= m_results.size())
        return {};
    const Result &r = m_results[index.row()];
    switch (role) {
    case NameRole: return r.name;
    case KindRole: return r.kind;
    case DetailRole: return r.detail;
    case IconRole:
        // base64url: caminhos com acento ou barra não sobrevivem ao id da URL.
        if (r.kind == u"window")
            return QStringLiteral("image://appicon/%1").arg(r.target);
        if (r.kind == u"app" || r.kind == u"file")
            return QStringLiteral("image://appicon/%1/%2").arg(r.kind, QString::fromLatin1(
                r.target.toUtf8().toBase64(QByteArray::Base64UrlEncoding | QByteArray::OmitTrailingEquals)));
        return QString();
    }
    return {};
}

QHash<int, QByteArray> AppSearch::roleNames() const
{
    return {{NameRole, "name"}, {KindRole, "kind"}, {IconRole, "icon"}, {DetailRole, "detail"}};
}

bool AppSearch::launch(int row)
{
    if (row < 0 || row >= m_results.size())
        return false;
    const Result &r = m_results[row];
    if (r.kind == u"window") {
        if (WindowList *windows = WindowList::instance())
            windows->activate(r.target.toULongLong());
        return true;
    }
    if (r.kind == u"app") {
        const std::wstring target = (QStringLiteral("shell:AppsFolder\\") + r.target).toStdWString();
        return reinterpret_cast<INT_PTR>(ShellExecuteW(nullptr, L"open", target.c_str(), nullptr, nullptr,
                                                        SW_SHOWNORMAL)) > 32;
    }
    if (r.kind == u"file") {
        const std::wstring target = QDir::toNativeSeparators(r.target).toStdWString();
        return reinterpret_cast<INT_PTR>(ShellExecuteW(nullptr, L"open", target.c_str(), nullptr, nullptr,
                                                        SW_SHOWNORMAL)) > 32;
    }
    if (r.kind == u"web") {
        QUrl url(QStringLiteral("https://www.google.com/search"));
        url.setQuery(QStringLiteral("q=") + QString::fromLatin1(QUrl::toPercentEncoding(r.target)));
        return QDesktopServices::openUrl(url);
    }
    // Calculadora: Enter copia o resultado.
    QGuiApplication::clipboard()->setText(r.target);
    return true;
}
