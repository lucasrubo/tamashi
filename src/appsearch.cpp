#include "appsearch.h"

#include <QClipboard>
#include <QDesktopServices>
#include <QGuiApplication>
#include <QJSEngine>
#include <QRegularExpression>
#include <QUrl>

#include <windows.h>
#include <shellapi.h>
#include <shlobj.h>
#include <shobjidl.h>

namespace {

constexpr int kMaxResults = 7;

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
}

void AppSearch::refreshIndex()
{
    if (m_indexedAt.isValid() && m_indexedAt.secsTo(QDateTime::currentDateTime()) < 60)
        return;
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
    QList<Result> out;

    if (!q.isEmpty()) {
        if (looksLikeMath(q)) {
            const QString value = evaluate(q);
            if (!value.isEmpty())
                out.append({QStringLiteral("calc"), value, m_query.trimmed() + QStringLiteral(" ="), value});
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
            if (out.size() >= kMaxResults - 1)
                break;
            out.append({QStringLiteral("app"), app->name, QStringLiteral("App"), app->parsingName});
        }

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
        return r.kind == u"app" ? QStringLiteral("image://appicon/app/") + QString::fromLatin1(QUrl::toPercentEncoding(r.target))
                                : QString();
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
    if (r.kind == u"app") {
        const std::wstring target = (QStringLiteral("shell:AppsFolder\\") + r.target).toStdWString();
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
