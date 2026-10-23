#include "dockcore.h"

#include <QDir>
#include <QMetaType>
#include <QRandomGenerator>
#include <QSet>

#include <algorithm>

namespace dockcore {

namespace {

const QStringList kEdges{"top", "bottom", "left", "right"};
const QStringList kAttach{"glued", "floating"};
const QStringList kBehaviors{"always", "autohide", "maximized"};
const QStringList kStyles{"frame", "dark", "light", "glass"};
const QStringList kShapes{"pill", "full"};
// painéis aceitos numa dock (nunca claude, apps, config)
const QStringList kWidgets{"media", "notifications", "tray", "calendar", "power", "controls",
                           "notes", "desktops", "cpu", "ram", "battery", "search"};
// anotação de lançamento vale 30 s
constexpr qint64 kLaunchWindowMs = 30000;

QString normalizedPath(const QString &path)
{
    return QDir::cleanPath(QDir::fromNativeSeparators(path)).toLower();
}

QString pickEnum(const QVariant &v, const QStringList &allowed, const QString &fallback)
{
    const QString s = v.toString();
    return allowed.contains(s) ? s : fallback;
}

bool isNumber(const QVariant &v)
{
    switch (v.typeId()) {
    case QMetaType::Int: case QMetaType::UInt: case QMetaType::LongLong: case QMetaType::ULongLong:
    case QMetaType::Double: case QMetaType::Float:
        return true;
    default:
        return false;
    }
}

QVariantMap defaultDock(const QString &id)
{
    return {{"id", id}, {"name", id == "main" ? "Janelas" : "Dock"}, {"screen", ""}, {"edge", "bottom"},
            {"offset", 0.5}, {"attach", "glued"}, {"behavior", "maximized"}, {"style", "frame"},
            {"shape", "pill"}, {"iconSize", 40}, {"group", false}, {"pinned", QVariantList()},
            {"widgets", QVariantList()}};
}

QVariantList toVariantList(const QStringList &l)
{
    QVariantList out;
    for (const QString &s : l)
        out << s;
    return out;
}

// Lista de strings de um valor que pode ser string solta (formato antigo) ou lista.
QStringList stringsOf(const QVariant &v)
{
    if (v.typeId() == QMetaType::QString)
        return v.toString().isEmpty() ? QStringList() : QStringList{v.toString()};
    return v.toStringList();
}

// Tira `panels` de cada canto; cantos que ficam vazios somem.
QVariantMap stripCorners(const QVariantMap &corners, const QSet<QString> &panels)
{
    QVariantMap out;
    for (auto it = corners.constBegin(); it != corners.constEnd(); ++it) {
        QStringList kept;
        for (const QString &p : stringsOf(it.value()))
            if (!panels.contains(p))
                kept << p;
        if (!kept.isEmpty())
            out.insert(it.key(), toVariantList(kept));
    }
    return out;
}

QVariantMap docksMapOf(const QVariantMap &docks, const QVariantList &list)
{
    return {{"enabled", docks.value("enabled", true).toBool()},
            {"windowsDock", docks.value("windowsDock", "main").toString()},
            {"list", list}};
}

} // namespace

QString newId(const QStringList &taken)
{
    static const char chars[] = "abcdefghijklmnopqrstuvwxyz0123456789";
    for (;;) {
        QString id = "d";
        for (int i = 0; i < 6; ++i)
            id += QLatin1Char(chars[QRandomGenerator::global()->bounded(36)]);
        if (!taken.contains(id))
            return id;
    }
}

QVariantList normalize(const QVariantMap &docks)
{
    QVariantList out;
    QStringList ids;
    QSet<QString> usedWidgets;
    for (const QVariant &entry : docks.value("list").toList()) {
        if (entry.typeId() != QMetaType::QVariantMap)
            continue;
        const QVariantMap in = entry.toMap();
        QString id = in.value("id").toString();
        if (id.isEmpty() || ids.contains(id))
            id = newId(ids);
        ids << id;

        QVariantMap d = defaultDock(id);
        const QString name = in.value("name").toString();
        if (!name.isEmpty())
            d["name"] = name;
        d["screen"] = in.value("screen").toString();
        d["edge"] = pickEnum(in.value("edge"), kEdges, "bottom");
        d["attach"] = pickEnum(in.value("attach"), kAttach, "glued");
        d["behavior"] = pickEnum(in.value("behavior"), kBehaviors, "maximized");
        d["style"] = pickEnum(in.value("style"), kStyles, "frame");
        d["shape"] = pickEnum(in.value("shape"), kShapes, "pill");
        const QVariant off = in.value("offset");
        d["offset"] = isNumber(off) ? std::clamp(off.toDouble(), 0.0, 1.0) : 0.5;
        const int size = in.value("iconSize").toInt();
        d["iconSize"] = (size == 32 || size == 40 || size == 48) ? size : 40;
        d["group"] = in.value("group").toBool();

        QVariantList pinned;
        for (const QVariant &p : in.value("pinned").toList())
            if (p.typeId() == QMetaType::QVariantMap)
                pinned << p;
        d["pinned"] = pinned;

        QVariantList widgets;
        for (const QString &w : in.value("widgets").toStringList()) {
            if (!kWidgets.contains(w) || usedWidgets.contains(w))
                continue;
            usedWidgets.insert(w);
            widgets << w;
        }
        d["widgets"] = widgets;
        out << d;
    }
    if (out.isEmpty())
        out << defaultDock("main");
    return out;
}

QString windowsDockId(const QVariantMap &docks, const QVariantList &normalized)
{
    const QString want = docks.value("windowsDock").toString();
    for (const QVariant &d : normalized)
        if (d.toMap().value("id").toString() == want)
            return want;
    return normalized.isEmpty() ? QString() : normalized.first().toMap().value("id").toString();
}

QVariantMap placeWidget(const QVariantMap &shell, const QString &panel, const QString &dockId, int index)
{
    if (!kWidgets.contains(panel))
        return {};
    const QVariantMap docks = shell.value("docks").toMap();
    QVariantList list = normalize(docks);

    int target = -1;
    if (!dockId.isEmpty()) {
        for (int i = 0; i < list.size(); ++i)
            if (list[i].toMap().value("id").toString() == dockId)
                target = i;
        if (target < 0)
            return {};
    }

    // um painel mora num lugar só: sai de todas as docks e, se vai para uma dock, dos cantos
    for (int i = 0; i < list.size(); ++i) {
        QVariantMap d = list[i].toMap();
        QVariantList w = d.value("widgets").toList();
        w.removeAll(panel);
        if (i == target) {
            const int at = (index < 0 || index > w.size()) ? w.size() : index;
            w.insert(at, panel);
        }
        d["widgets"] = w;
        list[i] = d;
    }

    QVariantMap corners = shell.value("widgets").toMap().value("corners").toMap();
    if (target >= 0)
        corners = stripCorners(corners, {panel});

    QVariantMap newDocks = docksMapOf(docks, list);
    newDocks["windowsDock"] = windowsDockId(docks, list);
    return {{"docks", newDocks}, {"corners", corners}};
}

QVariantMap effectiveCorners(const QVariantMap &corners, const QVariantList &normalized, bool enabled)
{
    if (!enabled)
        return corners;
    QSet<QString> inDocks;
    for (const QVariant &d : normalized)
        for (const QString &w : d.toMap().value("widgets").toStringList())
            inDocks.insert(w);
    return stripCorners(corners, inDocks);
}

QVariantMap migrate(const QVariantMap &userShell, bool userFileExists)
{
    // sem shell.json do usuário é instalação nova (docks ligadas pelo padrão); com docks já migrou
    if (!userFileExists || userShell.contains("docks"))
        return {};
    QVariantMap main = defaultDock("main");
    main["pinned"] = userShell.value("apps").toMap().value("pinned").toList();
    return {{"enabled", false}, {"windowsDock", "main"}, {"list", QVariantList{main}}};
}

QString decideOwner(QList<Launch> &pending, const NewWindow &w, const Foreground &fg, qint64 now)
{
    pending.removeIf([now](const Launch &l) { return now - l.at > kLaunchWindowMs; });

    // regra 1: a anotação mais antiga do mesmo app (pela chave do app ou pela do exe)
    const auto valid = [](const QString &k) { return !k.isEmpty() && k != u"e:"; };
    const QStringList winKeys{w.app, w.exeKey};
    const auto sameApp = [&](const Launch &l) {
        for (const QString &k : {l.app, l.exe})
            if (valid(k) && winKeys.contains(k))
                return true;
        return false;
    };
    int best = -1;
    for (int i = 0; i < pending.size(); ++i)
        if (sameApp(pending[i]) && (best < 0 || pending[i].at < pending[best].at))
            best = i;
    if (best >= 0) {
        const QString dock = pending[best].dock;
        pending.removeAt(best);
        return dock;
    }

    // regra 2: mesmo app e processo da janela em foco que tem dono (hospedeiros não herdam)
    const QString exe = w.exeName.toLower();
    const bool host = exe == "explorer.exe" || exe == "applicationframehost.exe";
    if (!host && !fg.owner.isEmpty() && !w.app.isEmpty() && fg.app == w.app && fg.pid == w.pid)
        return fg.owner;
    return QString();
}

QString ownerAfterRestart(const QString &app, const QVariantList &normalized, const QString &windowsDock)
{
    QString found;
    for (const QVariant &dv : normalized) {
        const QVariantMap d = dv.toMap();
        const QString id = d.value("id").toString();
        if (id == windowsDock)
            continue;
        for (const QVariant &pv : d.value("pinned").toList()) {
            const QVariantMap p = pv.toMap();
            if (appKeyOf(p.value("aumid").toString(), p.value("exe").toString()) != app)
                continue;
            if (!found.isEmpty())
                return QString(); // fixado em mais de uma dock: ambíguo
            found = id;
            break;
        }
    }
    return found;
}

bool showsIn(const QString &dock, const QString &owner, const QVariantList &normalized, const QString &windowsDock)
{
    if (dock.isEmpty())
        return true;
    if (dock != windowsDock)
        return owner == dock;
    if (owner.isEmpty() || owner == windowsDock)
        return true;
    for (const QVariant &dv : normalized)
        if (dv.toMap().value("id").toString() == owner)
            return false; // é de uma dock lançadora
    return true;
}

QString appKeyOf(const QString &aumid, const QString &exe)
{
    if (!aumid.isEmpty())
        return QStringLiteral("a:") + aumid.toLower();
    return QStringLiteral("e:") + normalizedPath(exe);
}

QString exeKeyOf(const QString &exe)
{
    const QString path = normalizedPath(exe);
    if (exe.isEmpty() || path.endsWith(u"/explorer.exe") || path == u"explorer.exe"
        || path.endsWith(u"/applicationframehost.exe") || path == u"applicationframehost.exe")
        return QString();
    return QStringLiteral("e:") + path;
}

int maxReserve(const QList<Reserve> &reserves, const QString &screen, const QString &edge)
{
    int best = 0;
    for (const Reserve &r : reserves)
        if (r.screen == screen && r.edge == edge)
            best = qMax(best, r.px);
    return best;
}

} // namespace dockcore
